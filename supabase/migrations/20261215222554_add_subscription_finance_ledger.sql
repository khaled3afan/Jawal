alter table public.shop_subscriptions add column if not exists price_syp numeric(14,2) not null default 0;
update public.shop_subscriptions ss set price_syp=coalesce((select p.amount_syp from public.subscription_payment_requests p where p.subscription_id=ss.id and p.status='approved' and p.amount_syp>0 order by p.reviewed_at desc nulls last limit 1),case ss.plan_code when 'monthly' then (select monthly_price_syp from public.subscription_payment_settings where id=1) when 'yearly' then (select yearly_price_syp from public.subscription_payment_settings where id=1) else 0 end,0);
create table if not exists public.subscription_payment_transactions (
 id uuid primary key default gen_random_uuid(),
 payment_request_id uuid not null unique references public.subscription_payment_requests(id) on delete restrict,
 subscription_id uuid not null references public.shop_subscriptions(id) on delete restrict,
 root_shop_id uuid not null references public.shops(id) on delete restrict,
 owner_id uuid not null references public.profiles(id) on delete restrict,
 plan_code text not null check(plan_code in ('monthly','yearly')),
 amount_syp numeric(14,2) not null check(amount_syp>0),
 payment_method text not null check(payment_method in ('shamcash','whatsapp')),
 transaction_reference text,
 paid_at timestamptz not null default now(),
 recorded_by uuid not null references auth.users(id),
 admin_note text,
 created_at timestamptz not null default now()
);
insert into public.subscription_payment_transactions(payment_request_id,subscription_id,root_shop_id,owner_id,plan_code,amount_syp,payment_method,transaction_reference,paid_at,recorded_by,admin_note)
select p.id,p.subscription_id,p.root_shop_id,p.owner_id,p.plan_code,p.amount_syp,p.payment_method,p.transaction_reference,coalesce(p.reviewed_at,p.updated_at,p.created_at),coalesce(p.reviewed_by,p.owner_id),p.admin_note
from public.subscription_payment_requests p where p.status='approved' and p.subscription_id is not null and p.amount_syp>0 on conflict(payment_request_id) do nothing;
alter table public.subscription_payment_transactions enable row level security;
revoke all on public.subscription_payment_transactions from anon,authenticated;
grant select on public.subscription_payment_transactions to authenticated;
drop policy if exists "Primary owner can read subscription payment transactions" on public.subscription_payment_transactions;
create policy "Primary owner can read subscription payment transactions" on public.subscription_payment_transactions for select to authenticated using(private.is_primary_admin());
create or replace function public.admin_confirm_subscription_payment(p_request_id uuid,p_received_amount_syp numeric,p_admin_note text default null)
returns uuid language plpgsql security definer set search_path='' as $function$
declare v_request public.subscription_payment_requests%rowtype; v_subscription_id uuid;
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 if p_received_amount_syp is null or p_received_amount_syp<=0 or p_received_amount_syp>1000000000 then raise exception 'received amount must be greater than zero and within the allowed range'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.subscription_payment_requests where id=p_request_id for update;
 if not found then raise exception 'payment request not found'; end if;
 if v_request.status not in ('pending_review','pending_contact') then raise exception 'payment request has already been reviewed'; end if;
 v_subscription_id:=public.admin_activate_shop_subscription(v_request.root_shop_id,v_request.plan_code,'طلب دفع '||left(v_request.id::text,8)||case when nullif(btrim(p_admin_note),'') is null then '' else ' — '||btrim(p_admin_note) end);
 update public.shop_subscriptions set price_syp=p_received_amount_syp where id=v_subscription_id;
 update public.subscription_payment_requests set status='approved',amount_syp=p_received_amount_syp,admin_note=nullif(btrim(p_admin_note),''),reviewed_by=auth.uid(),reviewed_at=now(),subscription_id=v_subscription_id,updated_at=now() where id=p_request_id;
 insert into public.subscription_payment_transactions(payment_request_id,subscription_id,root_shop_id,owner_id,plan_code,amount_syp,payment_method,transaction_reference,paid_at,recorded_by,admin_note)
 values(v_request.id,v_subscription_id,v_request.root_shop_id,v_request.owner_id,v_request.plan_code,p_received_amount_syp,v_request.payment_method,v_request.transaction_reference,now(),auth.uid(),nullif(btrim(p_admin_note),''));
 return v_subscription_id;
end;$function$;
revoke all on function public.admin_confirm_subscription_payment(uuid,numeric,text) from public,anon;
grant execute on function public.admin_confirm_subscription_payment(uuid,numeric,text) to authenticated;
create or replace function public.admin_review_subscription_payment_request(p_request_id uuid,p_action text,p_admin_note text default null)
returns uuid language plpgsql set search_path='' as $function$
declare v_request public.subscription_payment_requests%rowtype;
begin
 if auth.uid() is null or not private.is_primary_admin() then raise exception 'not authorized'; end if;
 if p_action<>'reject' then raise exception 'Use admin_confirm_subscription_payment to record and approve a verified payment'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.subscription_payment_requests where id=p_request_id for update;
 if not found then raise exception 'payment request not found'; end if;
 if v_request.status not in ('pending_review','pending_contact') then raise exception 'payment request has already been reviewed'; end if;
 update public.subscription_payment_requests set status='rejected',admin_note=nullif(btrim(p_admin_note),''),reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now() where id=p_request_id;
 return null;
end;$function$;
revoke all on function public.admin_review_subscription_payment_request(uuid,text,text) from public,anon;
grant execute on function public.admin_review_subscription_payment_request(uuid,text,text) to authenticated;
create or replace function public.admin_activate_shop_subscription(p_root_shop_id uuid,p_plan_code text,p_admin_note text default null)
returns uuid language plpgsql set search_path='' as $function$
declare v_owner_id uuid; v_subscription_id uuid; v_start timestamptz:=now(); v_base_end timestamptz; v_end timestamptz;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_plan_code not in ('monthly','yearly') then raise exception 'plan must be monthly or yearly'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select s.owner_id into v_owner_id from public.shops s where s.id=p_root_shop_id and s.parent_shop_id is null and not s.is_demo for update;
 if not found then raise exception 'root shop not found'; end if;
 select max(ss.ends_at) into v_base_end from public.shop_subscriptions ss where ss.root_shop_id=p_root_shop_id and ss.is_current and ss.status in ('trialing','active') and ss.ends_at>v_start;
 update public.shop_subscriptions set is_current=false,status=case when ends_at>now() then 'cancelled' else 'expired' end,updated_at=now() where root_shop_id=p_root_shop_id and is_current;
 v_end:=greatest(v_start,coalesce(v_base_end,v_start))+case when p_plan_code='monthly' then interval '30 days' else interval '365 days' end;
 insert into public.shop_subscriptions(root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,created_by,admin_note) values(p_root_shop_id,v_owner_id,p_plan_code,'active',v_start,v_end,true,auth.uid(),nullif(btrim(p_admin_note),'')) returning id into v_subscription_id;
 return v_subscription_id;
end;$function$;
comment on table public.subscription_payment_transactions is 'Owner-only immutable ledger of subscription payments confirmed as received.';
