alter table public.email_outbox drop constraint if exists email_outbox_event_type_check;
alter table public.email_outbox add constraint email_outbox_event_type_check check(event_type in('order_completed','merchant_activated','subscription_expiring_7d','subscription_expiring_3d','subscription_expiring_1d','subscription_expiring_today','subscription_expired'));
create or replace function private.enqueue_subscription_expiry_emails()
returns integer language plpgsql security definer set search_path='' as $function$
declare v_token text; v_sub record; v_event_type text; v_outbox_id uuid; v_count integer:=0; v_days integer;
begin
 select decrypted_secret into v_token from vault.decrypted_secrets where name='jawal_edge_service_role_jwt';
 if v_token is null then raise exception 'Missing Vault secret jawal_edge_service_role_jwt'; end if;
 for v_sub in
  select ss.id,ss.owner_id,ss.root_shop_id,ss.plan_code,ss.ends_at,s.name as shop_name,u.email as recipient,
  ((ss.ends_at at time zone 'Asia/Damascus')::date-(now() at time zone 'Asia/Damascus')::date) as days_left
  from public.shop_subscriptions ss join public.shops s on s.id=ss.root_shop_id join auth.users u on u.id=ss.owner_id
  where ss.is_current and ss.status in('active','trialing') and not s.is_demo and s.parent_shop_id is null and nullif(btrim(u.email),'') is not null
 loop
  v_days:=v_sub.days_left;
  v_event_type:=case when v_days=7 then 'subscription_expiring_7d' when v_days=3 then 'subscription_expiring_3d' when v_days=1 then 'subscription_expiring_1d' when v_days=0 then 'subscription_expiring_today' when v_sub.ends_at<=now() then 'subscription_expired' else null end;
  if v_event_type is null then continue; end if;
  v_outbox_id:=null;
  insert into public.email_outbox(event_type,entity_id,recipient,payload) values(v_event_type,v_sub.id,v_sub.recipient,jsonb_build_object('shop_name',v_sub.shop_name,'plan_code',v_sub.plan_code,'ends_at',v_sub.ends_at,'days_left',greatest(v_days,0))) on conflict(event_type,entity_id) do nothing returning id into v_outbox_id;
  if v_outbox_id is not null then
   begin
    perform net.http_post(url:='https://xcgyliicitfyersrkgza.supabase.co/functions/v1/send-transactional-email',headers:=jsonb_build_object('Content-Type','application/json','Authorization','Bearer '||v_token),body:=jsonb_build_object('type','INSERT','schema','public','table','email_outbox','record',jsonb_build_object('id',v_outbox_id)),timeout_milliseconds:=5000);
    v_count:=v_count+1;
   exception when others then
    update public.email_outbox set status='failed',next_attempt_at=now()+interval '2 minutes',last_error=left('Initial dispatch failed: '||sqlerrm,1000) where id=v_outbox_id;
   end;
  end if;
 end loop;
 return v_count;
end;$function$;
revoke all on function private.enqueue_subscription_expiry_emails() from public,anon,authenticated;
grant execute on function private.enqueue_subscription_expiry_emails() to postgres;
select cron.unschedule(jobid) from cron.job where jobname='jawal-subscription-expiry-email-reminders';
select cron.schedule('jawal-subscription-expiry-email-reminders','0 5 * * *','select private.enqueue_subscription_expiry_emails();');
