-- Manual subscription payments: Sham Cash transfer reference or WhatsApp coordination.
create table public.subscription_payment_settings (
  id smallint primary key default 1 check (id = 1),
  shamcash_enabled boolean not null default false,
  shamcash_wallet_number text,
  shamcash_account_name text,
  whatsapp_enabled boolean not null default false,
  whatsapp_number text,
  transfer_instructions text,
  monthly_price_syp numeric(14,2),
  yearly_price_syp numeric(14,2),
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now(),
  constraint subscription_payment_settings_monthly_price_check check (monthly_price_syp is null or monthly_price_syp > 0),
  constraint subscription_payment_settings_yearly_price_check check (yearly_price_syp is null or yearly_price_syp > 0)
);

insert into public.subscription_payment_settings(id) values (1)
on conflict (id) do nothing;

create table public.subscription_payment_requests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  root_shop_id uuid not null references public.shops(id) on delete restrict,
  plan_code text not null check (plan_code in ('monthly','yearly')),
  payment_method text not null check (payment_method in ('shamcash','whatsapp')),
  status text not null check (status in ('pending_review','pending_contact','approved','rejected')),
  amount_syp numeric(14,2),
  transaction_reference text,
  wallet_number_snapshot text,
  wallet_name_snapshot text,
  whatsapp_number_snapshot text,
  instructions_snapshot text,
  admin_note text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  subscription_id uuid references public.shop_subscriptions(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint subscription_payment_requests_amount_check check (amount_syp is null or amount_syp > 0),
  constraint subscription_payment_requests_review_state_check check (
    (status in ('approved','rejected') and reviewed_at is not null and reviewed_by is not null)
    or (status in ('pending_review','pending_contact') and reviewed_at is null and reviewed_by is null)
  ),
  constraint subscription_payment_requests_reference_check check (
    (payment_method = 'shamcash' and transaction_reference is not null and length(btrim(transaction_reference)) > 0)
    or (payment_method = 'whatsapp' and transaction_reference is null)
  )
);

create index subscription_payment_requests_owner_created_idx
  on public.subscription_payment_requests(owner_id, created_at desc);
create index subscription_payment_requests_status_created_idx
  on public.subscription_payment_requests(status, created_at);
create unique index subscription_payment_requests_transfer_reference_uidx
  on public.subscription_payment_requests(lower(btrim(transaction_reference)))
  where transaction_reference is not null;

alter table public.subscription_payment_settings enable row level security;
alter table public.subscription_payment_requests enable row level security;

grant select, update on public.subscription_payment_settings to authenticated;
grant select, insert on public.subscription_payment_requests to authenticated;
grant update on public.subscription_payment_requests to authenticated;

create policy subscription_payment_settings_read on public.subscription_payment_settings
for select to authenticated
using (
  private.is_admin()
  or exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.account_type = 'merchant'
  )
);
create policy subscription_payment_settings_admin_update on public.subscription_payment_settings
for update to authenticated
using (private.is_admin())
with check (private.is_admin());

create policy subscription_payment_requests_read on public.subscription_payment_requests
for select to authenticated
using (owner_id = (select auth.uid()) or private.is_admin());
create policy subscription_payment_requests_insert on public.subscription_payment_requests
for insert to authenticated
with check (
  owner_id = (select auth.uid())
  and exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.account_type = 'merchant'
  )
);
create policy subscription_payment_requests_admin_update on public.subscription_payment_requests
for update to authenticated
using (private.is_admin())
with check (private.is_admin());

create or replace function public.prepare_subscription_payment_request()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_settings public.subscription_payment_settings%rowtype;
  v_price numeric(14,2);
begin
  if auth.uid() is null or new.owner_id is distinct from auth.uid() then
    raise exception 'not authorized';
  end if;
  if not exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.account_type = 'merchant'
  ) then
    raise exception 'هذه الخدمة مخصصة لحسابات التجار فقط.';
  end if;
  if not exists (
    select 1 from public.shops s
    where s.id = new.root_shop_id
      and s.parent_shop_id is null
      and s.owner_id = auth.uid()
      and not s.is_demo
      and s.status = 'active'
  ) then
    raise exception 'المتجر الرئيسي غير موجود أو غير متاح لهذا الحساب.';
  end if;

  select * into v_settings
  from public.subscription_payment_settings
  where id = 1;
  if not found then
    raise exception 'إعدادات الدفع غير مكتملة. تواصل مع الإدارة.';
  end if;

  if new.plan_code = 'monthly' then
    v_price := v_settings.monthly_price_syp;
  elsif new.plan_code = 'yearly' then
    v_price := v_settings.yearly_price_syp;
  else
    raise exception 'نوع الاشتراك غير صالح.';
  end if;

  if new.payment_method = 'shamcash' then
    if not v_settings.shamcash_enabled
       or nullif(btrim(v_settings.shamcash_wallet_number), '') is null
       or v_price is null or v_price <= 0 then
      raise exception 'الدفع عبر شام كاش غير متاح حالياً أو لم يحدد المدير السعر وبيانات المحفظة.';
    end if;
    new.transaction_reference := nullif(btrim(new.transaction_reference), '');
    if new.transaction_reference is null or length(new.transaction_reference) > 120 then
      raise exception 'أدخل رقم عملية التحويل الصحيح.';
    end if;
    new.status := 'pending_review';
  elsif new.payment_method = 'whatsapp' then
    if not v_settings.whatsapp_enabled
       or nullif(btrim(v_settings.whatsapp_number), '') is null then
      raise exception 'التواصل عبر واتساب غير متاح حالياً.';
    end if;
    new.transaction_reference := null;
    new.status := 'pending_contact';
  else
    raise exception 'وسيلة الدفع غير صالحة.';
  end if;

  new.amount_syp := v_price;
  new.wallet_number_snapshot := v_settings.shamcash_wallet_number;
  new.wallet_name_snapshot := v_settings.shamcash_account_name;
  new.whatsapp_number_snapshot := v_settings.whatsapp_number;
  new.instructions_snapshot := v_settings.transfer_instructions;
  new.admin_note := null;
  new.reviewed_by := null;
  new.reviewed_at := null;
  new.subscription_id := null;
  return new;
end;
$$;

create trigger subscription_payment_requests_prepare
before insert on public.subscription_payment_requests
for each row execute function public.prepare_subscription_payment_request();

revoke all on function public.prepare_subscription_payment_request() from public, anon, authenticated;

-- Extend an existing active subscription instead of discarding its remaining time.
create or replace function public.admin_activate_shop_subscription(
  p_root_shop_id uuid,
  p_plan_code text,
  p_admin_note text default null
)
returns uuid
language plpgsql
set search_path = ''
as $$
declare
  v_owner_id uuid;
  v_subscription_id uuid;
  v_start timestamptz := now();
  v_base_end timestamptz;
  v_end timestamptz;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  if p_plan_code not in ('monthly','yearly') then
    raise exception 'plan must be monthly or yearly';
  end if;
  if p_admin_note is not null and char_length(p_admin_note) > 1000 then
    raise exception 'admin note is too long';
  end if;

  select s.owner_id into v_owner_id
  from public.shops s
  where s.id = p_root_shop_id and s.parent_shop_id is null and not s.is_demo
  for update;
  if not found then
    raise exception 'root shop not found';
  end if;

  select max(ss.ends_at) into v_base_end
  from public.shop_subscriptions ss
  where ss.root_shop_id = p_root_shop_id
    and ss.is_current
    and ss.status in ('trialing','active')
    and ss.ends_at > v_start;

  update public.shop_subscriptions
  set is_current = false,
      status = case when ends_at > now() then 'cancelled' else 'expired' end,
      updated_at = now()
  where root_shop_id = p_root_shop_id and is_current;

  v_end := greatest(v_start, coalesce(v_base_end, v_start))
    + case when p_plan_code = 'monthly' then interval '30 days' else interval '365 days' end;

  insert into public.shop_subscriptions(
    root_shop_id, owner_id, plan_code, status, starts_at, ends_at,
    is_current, created_by, admin_note
  )
  values(
    p_root_shop_id, v_owner_id, p_plan_code, 'active', v_start, v_end,
    true, auth.uid(), nullif(btrim(p_admin_note), '')
  )
  returning id into v_subscription_id;

  return v_subscription_id;
end;
$$;

revoke all on function public.admin_activate_shop_subscription(uuid,text,text) from public, anon;
grant execute on function public.admin_activate_shop_subscription(uuid,text,text) to authenticated;

create or replace function public.admin_review_subscription_payment_request(
  p_request_id uuid,
  p_action text,
  p_admin_note text default null
)
returns uuid
language plpgsql
set search_path = ''
as $$
declare
  v_request public.subscription_payment_requests%rowtype;
  v_subscription_id uuid;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  if p_action not in ('approve','reject') then
    raise exception 'invalid action';
  end if;
  if p_admin_note is not null and char_length(p_admin_note) > 1000 then
    raise exception 'admin note is too long';
  end if;

  select * into v_request
  from public.subscription_payment_requests
  where id = p_request_id
  for update;
  if not found then
    raise exception 'payment request not found';
  end if;
  if v_request.status not in ('pending_review','pending_contact') then
    raise exception 'payment request has already been reviewed';
  end if;

  if p_action = 'approve' then
    v_subscription_id := public.admin_activate_shop_subscription(
      v_request.root_shop_id,
      v_request.plan_code,
      'طلب دفع ' || left(v_request.id::text, 8) || case
        when nullif(btrim(p_admin_note), '') is null then ''
        else ' — ' || btrim(p_admin_note)
      end
    );
    update public.subscription_payment_requests
    set status = 'approved',
        admin_note = nullif(btrim(p_admin_note), ''),
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        subscription_id = v_subscription_id,
        updated_at = now()
    where id = p_request_id;
    return v_subscription_id;
  else
    update public.subscription_payment_requests
    set status = 'rejected',
        admin_note = nullif(btrim(p_admin_note), ''),
        reviewed_by = auth.uid(),
        reviewed_at = now(),
        updated_at = now()
    where id = p_request_id;
    return null;
  end if;
end;
$$;

revoke all on function public.admin_review_subscription_payment_request(uuid,text,text) from public, anon;
grant execute on function public.admin_review_subscription_payment_request(uuid,text,text) to authenticated;
