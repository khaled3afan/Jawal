alter table public.subscription_payment_transactions add column if not exists is_test boolean not null default false;
update public.subscription_payment_transactions set is_test=true;
alter table private.subscription_finance_snapshots add column if not exists is_test boolean not null default false;
update private.subscription_finance_snapshots set is_test=true;
create or replace function public.admin_get_subscription_finance_summary()
returns jsonb language plpgsql security definer set search_path='' as $function$
declare v_result jsonb;
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 select jsonb_build_object('total_received_syp',coalesce(sum(t.amount_syp),0),'received_this_month_syp',coalesce(sum(t.amount_syp) filter(where t.paid_at>=date_trunc('month',now())),0),'payments_count',count(t.id)) into v_result from public.subscription_payment_transactions t join public.shops s on s.id=t.root_shop_id where not s.is_demo and not t.is_test;
 return v_result||jsonb_build_object(
 'current_subscription_value_syp',(select coalesce(sum(fs.price_syp),0) from public.shop_subscriptions ss join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id and not fs.is_test join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo),
 'active_subscription_count',(select count(*) from public.shop_subscriptions ss join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id and not fs.is_test join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo),
 'expiring_14d_count',(select count(*) from public.shop_subscriptions ss join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id and not fs.is_test join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and ss.ends_at<=now()+interval '14 days' and not s.is_demo),
 'pending_payment_count',(select count(*) from public.subscription_payment_requests p join public.shops s on s.id=p.root_shop_id where p.status in('pending_review','pending_contact') and not s.is_demo),
 'pending_payment_amount_syp',(select coalesce(sum(p.amount_syp),0) from public.subscription_payment_requests p join public.shops s on s.id=p.root_shop_id where p.status in('pending_review','pending_contact') and not s.is_demo));
end;$function$;
create or replace function public.admin_list_subscription_finance_details()
returns table(shop_name text,plan_code text,ends_at timestamptz,price_syp numeric)
language plpgsql security definer set search_path='' as $function$
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 return query select s.name,ss.plan_code,ss.ends_at,fs.price_syp from public.shop_subscriptions ss join public.shops s on s.id=ss.root_shop_id join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id and not fs.is_test where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo order by ss.ends_at asc limit 300;
end;$function$;
