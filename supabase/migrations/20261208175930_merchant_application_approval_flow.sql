-- Merchant account registration is a request until an administrator approves it.
create table if not exists public.merchant_applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  requested_shop_name text not null check (char_length(btrim(requested_shop_name)) between 2 and 120),
  contact_phone text not null check (char_length(btrim(contact_phone)) between 5 and 30),
  governorate_id smallint references public.governorates(id),
  city text,
  address text,
  description text,
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  admin_note text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists merchant_applications_user_created_idx
  on public.merchant_applications(user_id, created_at desc);
create index if not exists merchant_applications_pending_created_idx
  on public.merchant_applications(created_at desc) where status='pending';
create unique index if not exists merchant_applications_one_pending_per_user
  on public.merchant_applications(user_id) where status='pending';

alter table public.merchant_applications enable row level security;
revoke all on public.merchant_applications from anon, authenticated;
grant select on public.merchant_applications to authenticated;
drop policy if exists "Users read own merchant applications" on public.merchant_applications;
create policy "Users read own merchant applications"
  on public.merchant_applications for select to authenticated
  using (user_id = (select auth.uid()));
drop policy if exists "Admins read merchant applications" on public.merchant_applications;
create policy "Admins read merchant applications"
  on public.merchant_applications for select to authenticated
  using (private.is_admin());

create or replace function public.submit_merchant_application(
  p_shop_name text,
  p_contact_phone text,
  p_governorate_id smallint default null,
  p_city text default null,
  p_address text default null,
  p_description text default null
) returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_id uuid;
begin
  if v_user_id is null then raise exception 'يجب تسجيل الدخول أولاً.'; end if;
  if char_length(btrim(coalesce(p_shop_name,''))) < 2 or char_length(btrim(p_shop_name)) > 120 then
    raise exception 'اسم المتجر يجب أن يكون بين حرفين و120 حرفاً.';
  end if;
  if char_length(btrim(coalesce(p_contact_phone,''))) < 5 or char_length(btrim(p_contact_phone)) > 30 then
    raise exception 'أدخل رقم هاتف صحيحاً للتواصل.';
  end if;
  if p_city is not null and char_length(p_city)>120 then raise exception 'اسم المدينة طويل جداً.'; end if;
  if p_address is not null and char_length(p_address)>250 then raise exception 'العنوان طويل جداً.'; end if;
  if p_description is not null and char_length(p_description)>1000 then raise exception 'الوصف أطول من الحد المسموح.'; end if;

  if not exists(select 1 from public.profiles p where p.id=v_user_id and p.account_type='customer') then
    raise exception 'هذا الحساب لديه صفة تاجر بالفعل أو لا يمكنه تقديم طلب جديد.';
  end if;
  if exists(select 1 from public.merchant_applications a where a.user_id=v_user_id and a.status='approved') then
    raise exception 'سبق اعتماد هذا الحساب كتاجر.';
  end if;

  select id into v_id from public.merchant_applications
  where user_id=v_user_id and status='pending'
  order by created_at desc limit 1;
  if v_id is not null then return v_id; end if;

  insert into public.merchant_applications(user_id,requested_shop_name,contact_phone,governorate_id,city,address,description)
  values(v_user_id,btrim(p_shop_name),btrim(p_contact_phone),p_governorate_id,
    nullif(btrim(p_city),''),nullif(btrim(p_address),''),nullif(btrim(p_description),''))
  returning id into v_id;
  return v_id;
end;
$function$;

create or replace function public.admin_review_merchant_application(
  p_application_id uuid,
  p_action text,
  p_admin_note text default null
) returns table(application_id uuid, application_status text, merchant_user_id uuid)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_application public.merchant_applications%rowtype;
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
  if p_action not in ('approve','reject') then raise exception 'action must be approve or reject'; end if;
  if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;

  select * into v_application from public.merchant_applications
  where id=p_application_id for update;
  if not found then raise exception 'merchant application not found'; end if;
  if v_application.status<>'pending' then raise exception 'this application has already been reviewed'; end if;

  if p_action='approve' then
    update public.profiles set account_type='merchant'
    where id=v_application.user_id and account_type='customer';
    if not found then raise exception 'the applicant account is no longer eligible for merchant approval'; end if;
    update public.merchant_applications
      set status='approved',admin_note=nullif(btrim(p_admin_note),''),reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now()
      where id=p_application_id;
    return query select p_application_id,'approved'::text,v_application.user_id;
  else
    update public.merchant_applications
      set status='rejected',admin_note=coalesce(nullif(btrim(p_admin_note),''),'تم رفض طلب حساب التاجر من الإدارة'),
          reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now()
      where id=p_application_id;
    return query select p_application_id,'rejected'::text,v_application.user_id;
  end if;
end;
$function$;

create or replace function public.prevent_profile_account_type_change()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.account_type is distinct from old.account_type and not private.is_admin() then
    raise exception 'account_type can only be changed by an administrator after reviewing a merchant application';
  end if;
  return new;
end;
$function$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_shop_name text := nullif(btrim(new.raw_user_meta_data ->> 'requested_shop_name'), '');
  v_phone text := nullif(btrim(coalesce(new.raw_user_meta_data ->> 'phone', new.phone)), '');
begin
  insert into public.profiles (id, display_name, phone, account_type, preferred_currency, governorate_id)
  values (
    new.id,
    nullif(new.raw_user_meta_data ->> 'display_name', ''),
    v_phone,
    'customer',
    case when new.raw_user_meta_data ->> 'preferred_currency' = 'SYP' then 'SYP' else 'USD' end,
    nullif(new.raw_user_meta_data ->> 'governorate_id', '')::smallint
  )
  on conflict (id) do nothing;

  if coalesce(new.raw_user_meta_data ->> 'request_merchant','false')='true'
     and v_shop_name is not null and v_phone is not null
     and char_length(v_shop_name) between 2 and 120
     and char_length(v_phone) between 5 and 30 then
    insert into public.merchant_applications(user_id,requested_shop_name,contact_phone)
    values(new.id,v_shop_name,v_phone)
    on conflict (user_id) where status='pending' do nothing;
  end if;
  return new;
end;
$function$;

revoke all on function public.submit_merchant_application(text,text,smallint,text,text,text) from public, anon;
grant execute on function public.submit_merchant_application(text,text,smallint,text,text,text) to authenticated;
revoke all on function public.admin_review_merchant_application(uuid,text,text) from public, anon;
grant execute on function public.admin_review_merchant_application(uuid,text,text) to authenticated;
