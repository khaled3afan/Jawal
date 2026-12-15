-- Expand user notifications and schedule admin reminders for expiring merchant subscriptions.
create or replace function private.create_admin_notification_for_event()
returns trigger language plpgsql security definer set search_path = ''
as $function$
declare v_category text; v_title text; v_body text; v_target text; v_entity_type text; v_severity text := 'info';
begin
  if tg_table_name = 'profiles' then
    v_category := 'user'; v_title := 'مستخدم جديد'; v_body := 'تم إنشاء حساب مستخدم جديد في المنصة.';
    v_target := 'users'; v_entity_type := 'profile';
  elsif tg_table_name = 'merchant_applications' then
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
  else return new;
  end if;
  insert into public.admin_notifications(category,severity,title,body,target_tab,entity_type,entity_id,dedupe_key)
  values(v_category,v_severity,v_title,v_body,v_target,v_entity_type,new.id,tg_table_name || ':' || new.id::text)
  on conflict(dedupe_key) do nothing;
  return new;
end;
$function$;

drop trigger if exists admin_notify_new_profile on public.profiles;
create trigger admin_notify_new_profile after insert on public.profiles
for each row execute function private.create_admin_notification_for_event();

create or replace function private.enqueue_admin_subscription_expiry_notifications()
returns integer language plpgsql security definer set search_path = ''
as $function$
declare v_sub record; v_key text; v_title text; v_body text; v_count integer := 0;
begin
  for v_sub in
    select ss.id,ss.ends_at,s.name as shop_name,
      ((ss.ends_at at time zone 'Asia/Damascus')::date -
       (now() at time zone 'Asia/Damascus')::date) as days_left
    from public.shop_subscriptions ss
    join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id and not fs.is_test
    join public.shops s on s.id=ss.root_shop_id
    where ss.is_current and ss.status in ('active','trialing') and ss.ends_at is not null
      and not s.is_demo and s.parent_shop_id is null
  loop
    if v_sub.ends_at <= now() then
      v_key := 'expired'; v_title := 'انتهى اشتراك متجر';
      v_body := 'انتهى اشتراك متجر ' || left(v_sub.shop_name,120) || '. يرجى مراجعة حالة المتجر.';
    elsif v_sub.days_left in (14,7,3,1,0) then
      v_key := 'days-' || v_sub.days_left::text; v_title := 'اشتراك متجر يقترب من الانتهاء';
      v_body := 'يتبقى ' || v_sub.days_left::text || ' يوم على انتهاء اشتراك متجر ' ||
        left(v_sub.shop_name,120) || '، بتاريخ ' ||
        to_char(v_sub.ends_at at time zone 'Asia/Damascus','YYYY-MM-DD') || '.';
    else continue;
    end if;
    insert into public.admin_notifications(category,severity,title,body,target_tab,entity_type,entity_id,dedupe_key)
    values('merchant','warning',v_title,v_body,'shops','shop_subscription',v_sub.id,
      'subscription-expiry:' || v_sub.id::text || ':' || v_key)
    on conflict(dedupe_key) do nothing;
    if found then v_count := v_count + 1; end if;
  end loop;
  return v_count;
end;
$function$;
revoke all on function private.enqueue_admin_subscription_expiry_notifications() from public,anon,authenticated;

do $schedule$
begin
  if not exists(select 1 from cron.job where jobname='jawal-admin-subscription-expiry-notifications') then
    perform cron.schedule('jawal-admin-subscription-expiry-notifications','0 5 * * *',
      'select private.enqueue_admin_subscription_expiry_notifications();');
  end if;
end;
$schedule$;
