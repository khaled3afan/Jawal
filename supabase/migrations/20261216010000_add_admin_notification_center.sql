-- Administrative notification center: shared events with per-admin read state.
create table if not exists public.admin_notifications (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in ('general','merchant','user')),
  severity text not null default 'info' check (severity in ('info','success','warning','urgent')),
  title text not null check (char_length(btrim(title)) between 3 and 160),
  body text not null check (char_length(btrim(body)) between 3 and 1000),
  target_tab text,
  entity_type text,
  entity_id uuid,
  dedupe_key text not null unique,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists admin_notifications_created_at_idx on public.admin_notifications(created_at desc);
create index if not exists admin_notifications_category_created_at_idx on public.admin_notifications(category, created_at desc);

create table if not exists public.admin_notification_reads (
  notification_id uuid not null references public.admin_notifications(id) on delete cascade,
  admin_id uuid not null references auth.users(id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (notification_id, admin_id)
);

alter table public.admin_notifications enable row level security;
alter table public.admin_notification_reads enable row level security;
revoke all on public.admin_notifications from anon, authenticated;
grant select on public.admin_notifications to authenticated;
drop policy if exists "Admins read administrative notifications" on public.admin_notifications;
create policy "Admins read administrative notifications" on public.admin_notifications for select to authenticated using (private.is_admin());

revoke all on public.admin_notification_reads from anon, authenticated;
grant select, insert, update on public.admin_notification_reads to authenticated;
drop policy if exists "Admins read their notification receipts" on public.admin_notification_reads;
create policy "Admins read their notification receipts" on public.admin_notification_reads for select to authenticated using (admin_id = (select auth.uid()) and private.is_admin());
drop policy if exists "Admins create their notification receipts" on public.admin_notification_reads;
create policy "Admins create their notification receipts" on public.admin_notification_reads for insert to authenticated with check (admin_id = (select auth.uid()) and private.is_admin());
drop policy if exists "Admins update their notification receipts" on public.admin_notification_reads;
create policy "Admins update their notification receipts" on public.admin_notification_reads for update to authenticated using (admin_id = (select auth.uid()) and private.is_admin()) with check (admin_id = (select auth.uid()) and private.is_admin());

create or replace function private.create_admin_notification_for_event()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare
  v_category text; v_title text; v_body text; v_target text; v_entity_type text; v_severity text := 'info';
begin
  if tg_table_name = 'merchant_applications' then
    v_category := 'merchant'; v_title := 'طلب حساب تاجر جديد';
    v_body := 'وصل طلب إنشاء متجر باسم: ' || left(coalesce(new.requested_shop_name, 'متجر جديد'), 140);
    v_target := 'merchantApplications'; v_entity_type := 'merchant_application'; v_severity := 'warning';
  elsif tg_table_name = 'product_requests' then
    v_category := 'merchant'; v_title := 'طلب إضافة منتج إلى الكتالوج';
    v_body := 'طلب التاجر إضافة المنتج: ' || left(coalesce(new.product_name, 'منتج جديد'), 160);
    v_target := 'requests'; v_entity_type := 'product_request';
  elsif tg_table_name = 'subscription_payment_requests' then
    v_category := 'merchant'; v_title := 'طلب اشتراك جديد';
    v_body := 'أرسل أحد التجار طلباً لمراجعة اشتراك متجره. افتح قسم طلبات الاشتراك للمراجعة.';
    v_target := 'payments'; v_entity_type := 'subscription_payment_request'; v_severity := 'warning';
  elsif tg_table_name = 'product_shop_review_reports' then
    v_category := 'user'; v_title := 'بلاغ جديد على تقييم';
    v_body := 'ورد بلاغ من أحد المستخدمين على تقييم متجر أو منتج، ويحتاج إلى مراجعة.';
    v_target := 'reviews'; v_entity_type := 'review_report'; v_severity := 'warning';
  elsif tg_table_name = 'orders' then
    v_category := 'user'; v_title := 'طلب شراء جديد';
    v_body := 'وصل طلب شراء جديد عبر المنصة. رقم الطلب: ' || left(coalesce(new.order_code, '—'), 40);
    v_target := 'allOrders'; v_entity_type := 'order';
  else
    return new;
  end if;
  insert into public.admin_notifications(category,severity,title,body,target_tab,entity_type,entity_id,dedupe_key)
  values(v_category,v_severity,v_title,v_body,v_target,v_entity_type,new.id,tg_table_name || ':' || new.id::text)
  on conflict(dedupe_key) do nothing;
  return new;
end;
$function$;
revoke all on function private.create_admin_notification_for_event() from public, anon, authenticated;

drop trigger if exists admin_notify_merchant_application on public.merchant_applications;
create trigger admin_notify_merchant_application after insert on public.merchant_applications for each row execute function private.create_admin_notification_for_event();
drop trigger if exists admin_notify_product_request on public.product_requests;
create trigger admin_notify_product_request after insert on public.product_requests for each row execute function private.create_admin_notification_for_event();
drop trigger if exists admin_notify_subscription_payment_request on public.subscription_payment_requests;
create trigger admin_notify_subscription_payment_request after insert on public.subscription_payment_requests for each row execute function private.create_admin_notification_for_event();
drop trigger if exists admin_notify_review_report on public.product_shop_review_reports;
create trigger admin_notify_review_report after insert on public.product_shop_review_reports for each row execute function private.create_admin_notification_for_event();
drop trigger if exists admin_notify_order on public.orders;
create trigger admin_notify_order after insert on public.orders for each row execute function private.create_admin_notification_for_event();

create or replace function public.admin_create_general_notification(p_title text,p_body text)
returns uuid language plpgsql security definer set search_path = ''
as $function$
declare v_id uuid;
begin
  if (select auth.uid()) is null or not private.is_admin() then raise exception 'Not authorized'; end if;
  if p_title is null or char_length(btrim(p_title)) not between 3 and 160 then raise exception 'عنوان الإشعار يجب أن يكون بين 3 و160 حرفاً'; end if;
  if p_body is null or char_length(btrim(p_body)) not between 3 and 1000 then raise exception 'نص الإشعار يجب أن يكون بين 3 و1000 حرف'; end if;
  insert into public.admin_notifications(category,severity,title,body,dedupe_key,created_by)
  values('general','info',btrim(p_title),btrim(p_body),'general:' || gen_random_uuid()::text,(select auth.uid()))
  returning id into v_id;
  return v_id;
end;
$function$;
revoke all on function public.admin_create_general_notification(text,text) from public, anon;
grant execute on function public.admin_create_general_notification(text,text) to authenticated;

do $publication$
begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime')
     and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='admin_notifications') then
    alter publication supabase_realtime add table public.admin_notifications;
  end if;
end;
$publication$;
