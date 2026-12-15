create table if not exists private.subscription_finance_snapshots(subscription_id uuid primary key references public.shop_subscriptions(id) on delete cascade,price_syp numeric(14,2) not null default 0 check(price_syp>=0),created_at timestamptz not null default now());
alter table private.subscription_finance_snapshots enable row level security;
revoke all on private.subscription_finance_snapshots from public,anon,authenticated;
insert into private.subscription_finance_snapshots(subscription_id,price_syp) select id,coalesce(price_syp,0) from public.shop_subscriptions on conflict(subscription_id) do nothing;
create or replace function public.admin_activate_shop_subscription(p_root_shop_id uuid,p_plan_code text,p_admin_note text default null)
returns uuid language plpgsql security definer set search_path='' as $function$
declare v_owner_id uuid; v_subscription_id uuid; v_start timestamptz:=now(); v_base_end timestamptz; v_end timestamptz; v_price_syp numeric(14,2);
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_plan_code not in('monthly','yearly') then raise exception 'plan must be monthly or yearly'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select s.owner_id into v_owner_id from public.shops s where s.id=p_root_shop_id and s.parent_shop_id is null and not s.is_demo for update;
 if not found then raise exception 'root shop not found'; end if;
 select case p_plan_code when 'monthly' then monthly_price_syp when 'yearly' then yearly_price_syp end into v_price_syp from public.subscription_payment_settings where id=1;
 v_price_syp:=coalesce(v_price_syp,0);
 select max(ss.ends_at) into v_base_end from public.shop_subscriptions ss where ss.root_shop_id=p_root_shop_id and ss.is_current and ss.status in('trialing','active') and ss.ends_at>v_start;
 update public.shop_subscriptions set is_current=false,status=case when ends_at>now() then 'cancelled' else 'expired' end,updated_at=now() where root_shop_id=p_root_shop_id and is_current;
 v_end:=greatest(v_start,coalesce(v_base_end,v_start))+case when p_plan_code='monthly' then interval '30 days' else interval '365 days' end;
 insert into public.shop_subscriptions(root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,created_by,admin_note) values(p_root_shop_id,v_owner_id,p_plan_code,'active',v_start,v_end,true,auth.uid(),nullif(btrim(p_admin_note),'')) returning id into v_subscription_id;
 insert into private.subscription_finance_snapshots(subscription_id,price_syp) values(v_subscription_id,v_price_syp) on conflict(subscription_id) do update set price_syp=excluded.price_syp;
 return v_subscription_id;
end;$function$;
revoke all on function public.admin_activate_shop_subscription(uuid,text,text) from public,anon;
grant execute on function public.admin_activate_shop_subscription(uuid,text,text) to authenticated;
create or replace function public.admin_confirm_subscription_payment(p_request_id uuid,p_received_amount_syp numeric,p_admin_note text default null)
returns uuid language plpgsql security definer set search_path='' as $function$
declare v_request public.subscription_payment_requests%rowtype; v_subscription_id uuid;
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 if p_received_amount_syp is null or p_received_amount_syp<=0 or p_received_amount_syp>1000000000 then raise exception 'received amount must be greater than zero and within the allowed range'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.subscription_payment_requests where id=p_request_id for update;
 if not found then raise exception 'payment request not found'; end if;
 if v_request.status not in('pending_review','pending_contact') then raise exception 'payment request has already been reviewed'; end if;
 v_subscription_id:=public.admin_activate_shop_subscription(v_request.root_shop_id,v_request.plan_code,'طلب دفع '||left(v_request.id::text,8)||case when nullif(btrim(p_admin_note),'') is null then '' else ' — '||btrim(p_admin_note) end);
 update private.subscription_finance_snapshots set price_syp=p_received_amount_syp where subscription_id=v_subscription_id;
 update public.subscription_payment_requests set status='approved',amount_syp=p_received_amount_syp,admin_note=nullif(btrim(p_admin_note),''),reviewed_by=auth.uid(),reviewed_at=now(),subscription_id=v_subscription_id,updated_at=now() where id=p_request_id;
 insert into public.subscription_payment_transactions(payment_request_id,subscription_id,root_shop_id,owner_id,plan_code,amount_syp,payment_method,transaction_reference,paid_at,recorded_by,admin_note)
 values(v_request.id,v_subscription_id,v_request.root_shop_id,v_request.owner_id,v_request.plan_code,p_received_amount_syp,v_request.payment_method,v_request.transaction_reference,now(),auth.uid(),nullif(btrim(p_admin_note),''));
 return v_subscription_id;
end;$function$;
create or replace function public.admin_get_subscription_finance_summary()
returns jsonb language plpgsql security definer set search_path='' as $function$
declare v_result jsonb;
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 select jsonb_build_object('total_received_syp',coalesce(sum(t.amount_syp),0),'received_this_month_syp',coalesce(sum(t.amount_syp) filter(where t.paid_at>=date_trunc('month',now())),0),'payments_count',count(t.id)) into v_result
 from public.subscription_payment_transactions t join public.shops s on s.id=t.root_shop_id where not s.is_demo;
 return v_result||jsonb_build_object(
 'current_subscription_value_syp',(select coalesce(sum(fs.price_syp),0) from public.shop_subscriptions ss join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo),
 'active_subscription_count',(select count(*) from public.shop_subscriptions ss join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo),
 'expiring_14d_count',(select count(*) from public.shop_subscriptions ss join public.shops s on s.id=ss.root_shop_id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and ss.ends_at<=now()+interval '14 days' and not s.is_demo),
 'pending_payment_count',(select count(*) from public.subscription_payment_requests p join public.shops s on s.id=p.root_shop_id where p.status in('pending_review','pending_contact') and not s.is_demo),
 'pending_payment_amount_syp',(select coalesce(sum(p.amount_syp),0) from public.subscription_payment_requests p join public.shops s on s.id=p.root_shop_id where p.status in('pending_review','pending_contact') and not s.is_demo));
end;$function$;
create or replace function public.admin_list_subscription_finance_details()
returns table(shop_name text,plan_code text,ends_at timestamptz,price_syp numeric)
language plpgsql security definer set search_path='' as $function$
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 return query select s.name,ss.plan_code,ss.ends_at,coalesce(fs.price_syp,0) from public.shop_subscriptions ss join public.shops s on s.id=ss.root_shop_id left join private.subscription_finance_snapshots fs on fs.subscription_id=ss.id where ss.is_current and ss.status in('active','trialing') and ss.ends_at>now() and not s.is_demo order by ss.ends_at asc limit 300;
end;$function$;
revoke all on function public.admin_get_subscription_finance_summary() from public,anon;
grant execute on function public.admin_get_subscription_finance_summary() to authenticated;
revoke all on function public.admin_list_subscription_finance_details() from public,anon;
grant execute on function public.admin_list_subscription_finance_details() to authenticated;
alter table public.shop_subscriptions drop column if exists price_syp;
