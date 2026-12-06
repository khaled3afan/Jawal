
alter table public.shops
 add column if not exists parent_shop_id uuid,
 add column if not exists root_shop_id uuid;

update public.shops set root_shop_id=id where root_shop_id is null;
alter table public.shops alter column root_shop_id set not null;
alter table public.shops
 add constraint shops_parent_shop_id_fkey foreign key(parent_shop_id) references public.shops(id) on delete restrict,
 add constraint shops_root_shop_id_fkey foreign key(root_shop_id) references public.shops(id) on delete restrict,
 add constraint shops_hierarchy_consistency_check check (
  (parent_shop_id is null and root_shop_id=id) or
  (parent_shop_id is not null and parent_shop_id=root_shop_id and root_shop_id<>id)
 );
create index shops_root_shop_idx on public.shops(root_shop_id);
create index shops_parent_shop_idx on public.shops(parent_shop_id) where parent_shop_id is not null;

create table public.shop_subscriptions (
 id uuid primary key default gen_random_uuid(),
 root_shop_id uuid not null references public.shops(id) on delete restrict,
 owner_id uuid not null references auth.users(id) on delete restrict,
 plan_code text not null check(plan_code in ('trial','monthly','yearly')),
 status text not null check(status in ('trialing','active','expired','cancelled')),
 starts_at timestamptz not null,
 ends_at timestamptz not null,
 is_current boolean not null default true,
 created_by uuid references auth.users(id) on delete set null,
 admin_note text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint shop_subscriptions_valid_period check(ends_at>starts_at),
 constraint shop_subscriptions_plan_status_check check(
  (plan_code='trial' and status in ('trialing','expired','cancelled')) or
  (plan_code in ('monthly','yearly') and status in ('active','expired','cancelled'))
 )
);
create unique index shop_subscriptions_one_current_per_root on public.shop_subscriptions(root_shop_id) where is_current;
create index shop_subscriptions_owner_idx on public.shop_subscriptions(owner_id);
create index shop_subscriptions_expiry_idx on public.shop_subscriptions(ends_at) where is_current;

create table public.merchant_trial_claims (
 owner_id uuid primary key references auth.users(id) on delete restrict,
 root_shop_id uuid not null unique references public.shops(id) on delete restrict,
 claimed_at timestamptz not null default now(),
 trial_starts_at timestamptz not null,
 trial_ends_at timestamptz not null,
 constraint merchant_trial_claims_valid_period check(trial_ends_at>trial_starts_at)
);

create table public.shop_branch_requests (
 id uuid primary key default gen_random_uuid(),
 root_shop_id uuid not null references public.shops(id) on delete restrict,
 owner_id uuid not null references auth.users(id) on delete restrict,
 governorate_id smallint references public.governorates(id) on delete set null,
 city text not null check(char_length(btrim(city)) between 1 and 120),
 area text,
 address text not null check(char_length(btrim(address)) between 1 and 300),
 description text,
 location extensions.geography(Point,4326) not null,
 phone text,
 whatsapp text,
 status text not null default 'pending' check(status in ('pending','approved','rejected')),
 admin_note text,
 reviewed_by uuid references auth.users(id) on delete set null,
 reviewed_at timestamptz,
 created_shop_id uuid references public.shops(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint shop_branch_requests_review_consistency check(
  (status='pending' and reviewed_at is null and reviewed_by is null and created_shop_id is null) or
  (status='rejected' and reviewed_at is not null and reviewed_by is not null and created_shop_id is null) or
  (status='approved' and reviewed_at is not null and reviewed_by is not null and created_shop_id is not null)
 )
);
create index shop_branch_requests_owner_idx on public.shop_branch_requests(owner_id,created_at desc);
create index shop_branch_requests_pending_idx on public.shop_branch_requests(created_at) where status='pending';

create or replace function private.shop_has_active_subscription(p_root_shop_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.shop_subscriptions ss
  where ss.root_shop_id=p_root_shop_id and ss.is_current
   and ss.status in ('trialing','active') and ss.starts_at<=now() and ss.ends_at>now());
$$;
revoke all on function private.shop_has_active_subscription(uuid) from public;
grant execute on function private.shop_has_active_subscription(uuid) to anon,authenticated;

create or replace function public.protect_shop_fields()
returns trigger language plpgsql set search_path=''
as $$
declare v_parent public.shops%rowtype; v_root_name text;
begin
 if tg_op='INSERT' then
  if new.parent_shop_id is null then
   new.root_shop_id:=new.id;
  else
   if not private.is_admin() then raise exception 'Branch shops can only be created by an administrator after approval'; end if;
   select * into v_parent from public.shops s where s.id=new.parent_shop_id for key share;
   if not found or v_parent.parent_shop_id is not null then raise exception 'A branch must reference an existing root shop'; end if;
   new.owner_id:=v_parent.owner_id; new.root_shop_id:=v_parent.id; new.name:=v_parent.name; new.is_demo:=v_parent.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=false; new.status:='active'; new.owner_id:=(select auth.uid());
  end if;
 else
  if old.parent_shop_id is null then
   new.parent_shop_id:=null; new.root_shop_id:=old.id;
  else
   if new.parent_shop_id is distinct from old.parent_shop_id or new.root_shop_id is distinct from old.root_shop_id then
    raise exception 'A branch cannot be moved to another root shop';
   end if;
   select s.name into v_root_name from public.shops s where s.id=old.root_shop_id;
   new.name:=v_root_name; new.owner_id:=old.owner_id; new.is_demo:=old.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=old.is_verified; new.status:=old.status; new.owner_id:=old.owner_id;
  end if;
 end if;
 return new;
end;
$$;

create or replace function public.sync_branch_names_from_root()
returns trigger language plpgsql set search_path=''
as $$
begin
 if old.parent_shop_id is null and new.name is distinct from old.name then
  update public.shops set name=new.name where parent_shop_id=new.id;
 end if;
 return new;
end;
$$;
drop trigger if exists shops_sync_branch_names on public.shops;
create trigger shops_sync_branch_names after update of name on public.shops
for each row execute function public.sync_branch_names_from_root();

create or replace function private.issue_first_merchant_trial()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_claimed_owner uuid; v_start timestamptz:=now(); v_end timestamptz:=now()+interval '90 days';
begin
 if new.parent_shop_id is not null or new.is_demo or auth.uid() is null or auth.uid()<>new.owner_id
  or not exists(select 1 from public.profiles p where p.id=new.owner_id and p.account_type='merchant') then
  return new;
 end if;
 insert into public.merchant_trial_claims(owner_id,root_shop_id,trial_starts_at,trial_ends_at)
 values(new.owner_id,new.id,v_start,v_end) on conflict(owner_id) do nothing returning owner_id into v_claimed_owner;
 if v_claimed_owner is not null then
  insert into public.shop_subscriptions(root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,created_by)
  values(new.id,new.owner_id,'trial','trialing',v_start,v_end,true,new.owner_id);
 end if;
 return new;
end;
$$;
revoke all on function private.issue_first_merchant_trial() from public,anon,authenticated;
drop trigger if exists shops_issue_first_trial on public.shops;
create trigger shops_issue_first_trial after insert on public.shops
for each row execute function private.issue_first_merchant_trial();

create or replace function public.admin_review_shop_branch_request(p_request_id uuid,p_action text,p_admin_note text default null)
returns table(request_id uuid,status text,created_shop_id uuid)
language plpgsql set search_path=''
as $$
declare v_request public.shop_branch_requests%rowtype; v_shop_id uuid;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_action not in ('approve','reject') then raise exception 'action must be approve or reject'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.shop_branch_requests r where r.id=p_request_id for update;
 if not found then raise exception 'branch request not found'; end if;
 if v_request.status<>'pending' then raise exception 'this request has already been reviewed'; end if;
 if p_action='reject' then
  update public.shop_branch_requests set status='rejected',
   admin_note=coalesce(nullif(btrim(p_admin_note),''),'تم رفض طلب الفرع'),
   reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now() where id=p_request_id;
  return query select p_request_id,'rejected'::text,null::uuid; return;
 end if;
 if not exists(select 1 from public.shops s where s.id=v_request.root_shop_id
  and s.parent_shop_id is null and s.owner_id=v_request.owner_id and not s.is_demo and s.status='active') then
  raise exception 'root shop is no longer valid';
 end if;
 if not private.shop_has_active_subscription(v_request.root_shop_id) then
  raise exception 'the root shop subscription is not active';
 end if;
 insert into public.shops(owner_id,name,description,governorate_id,address,location,city,area,parent_shop_id,root_shop_id)
 values(v_request.owner_id,'فرع',v_request.description,v_request.governorate_id,v_request.address,
  v_request.location,v_request.city,v_request.area,v_request.root_shop_id,v_request.root_shop_id)
 returning id into v_shop_id;
 if v_request.phone is not null and btrim(v_request.phone)<>'' then
  insert into public.shop_contacts(shop_id,type,value,is_primary) values(v_shop_id,'phone',btrim(v_request.phone),true);
 end if;
 if v_request.whatsapp is not null and btrim(v_request.whatsapp)<>'' then
  insert into public.shop_contacts(shop_id,type,value,is_primary) values(v_shop_id,'whatsapp',btrim(v_request.whatsapp),true);
 end if;
 update public.shop_branch_requests set status='approved',admin_note=nullif(btrim(p_admin_note),''),
  reviewed_by=auth.uid(),reviewed_at=now(),created_shop_id=v_shop_id,updated_at=now()
 where id=p_request_id;
 return query select p_request_id,'approved'::text,v_shop_id;
end;
$$;

create or replace function public.admin_activate_shop_subscription(p_root_shop_id uuid,p_plan_code text,p_admin_note text default null)
returns uuid language plpgsql set search_path=''
as $$
declare v_owner_id uuid; v_subscription_id uuid; v_start timestamptz:=now(); v_end timestamptz;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_plan_code not in ('monthly','yearly') then raise exception 'plan must be monthly or yearly'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select s.owner_id into v_owner_id from public.shops s
 where s.id=p_root_shop_id and s.parent_shop_id is null and not s.is_demo for update;
 if not found then raise exception 'root shop not found'; end if;
 update public.shop_subscriptions set is_current=false,
  status=case when ends_at>now() then 'cancelled' else 'expired' end,updated_at=now()
 where root_shop_id=p_root_shop_id and is_current;
 v_end:=case when p_plan_code='monthly' then v_start+interval '30 days' else v_start+interval '365 days' end;
 insert into public.shop_subscriptions(root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,created_by,admin_note)
 values(p_root_shop_id,v_owner_id,p_plan_code,'active',v_start,v_end,true,auth.uid(),nullif(btrim(p_admin_note),''))
 returning id into v_subscription_id;
 return v_subscription_id;
end;
$$;
revoke all on function public.admin_review_shop_branch_request(uuid,text,text) from public,anon;
grant execute on function public.admin_review_shop_branch_request(uuid,text,text) to authenticated;
revoke all on function public.admin_activate_shop_subscription(uuid,text,text) from public,anon;
grant execute on function public.admin_activate_shop_subscription(uuid,text,text) to authenticated;

alter table public.shop_subscriptions enable row level security;
alter table public.merchant_trial_claims enable row level security;
alter table public.shop_branch_requests enable row level security;
grant select,insert,update on public.shop_subscriptions to authenticated;
grant select on public.merchant_trial_claims to authenticated;
grant select,insert,update on public.shop_branch_requests to authenticated;

create policy shop_subscriptions_read on public.shop_subscriptions for select to authenticated
using(owner_id=(select auth.uid()) or private.is_admin());
create policy shop_subscriptions_admin_insert on public.shop_subscriptions for insert to authenticated
with check(private.is_admin());
create policy shop_subscriptions_admin_update on public.shop_subscriptions for update to authenticated
using(private.is_admin()) with check(private.is_admin());
create policy merchant_trial_claims_read on public.merchant_trial_claims for select to authenticated
using(owner_id=(select auth.uid()) or private.is_admin());
create policy shop_branch_requests_read on public.shop_branch_requests for select to authenticated
using(owner_id=(select auth.uid()) or private.is_admin());
create policy shop_branch_requests_insert on public.shop_branch_requests for insert to authenticated
with check(
 owner_id=(select auth.uid()) and status='pending' and reviewed_by is null and reviewed_at is null and created_shop_id is null
 and exists(select 1 from public.shops s where s.id=root_shop_id and s.parent_shop_id is null
  and s.owner_id=(select auth.uid()) and not s.is_demo and s.status='active')
 and private.shop_has_active_subscription(root_shop_id)
);
create policy shop_branch_requests_admin_update on public.shop_branch_requests for update to authenticated
using(private.is_admin()) with check(private.is_admin());

drop policy if exists shops_insert on public.shops;
drop policy if exists "shops insert" on public.shops;
create policy "shops insert" on public.shops for insert to authenticated
with check(
 (owner_id=(select auth.uid()) and parent_shop_id is null
  and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.account_type='merchant'))
 or private.is_admin()
);
drop policy if exists shops_read on public.shops;
drop policy if exists "shops read" on public.shops;
create policy "shops read" on public.shops for select to anon,authenticated
using((status='active' and not is_demo and private.shop_has_active_subscription(root_shop_id))
 or owner_id=(select auth.uid()) or private.is_admin());

drop policy if exists "contacts read" on public.shop_contacts;
create policy "contacts read" on public.shop_contacts for select to anon,authenticated
using(exists(select 1 from public.shops s where s.id=shop_contacts.shop_id and
 ((s.status='active' and not s.is_demo and private.shop_has_active_subscription(s.root_shop_id))
  or s.owner_id=(select auth.uid()) or private.is_admin())));

drop policy if exists "offers read" on public.shop_products;
create policy "offers read" on public.shop_products for select to anon,authenticated
using((is_active and exists(select 1 from public.shops s where s.id=shop_products.shop_id
 and s.status='active' and not s.is_demo and private.shop_has_active_subscription(s.root_shop_id)))
 or exists(select 1 from public.shops s where s.id=shop_products.shop_id
 and (s.owner_id=(select auth.uid()) or private.is_admin())));

create or replace function public.enforce_order_shop_subscription()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_root_shop_id uuid; v_status public.shop_status; v_is_demo boolean;
begin
 select s.root_shop_id,s.status,s.is_demo into v_root_shop_id,v_status,v_is_demo
 from public.shops s where s.id=new.shop_id;
 if not found or v_status<>'active' or v_is_demo or not private.shop_has_active_subscription(v_root_shop_id) then
  raise exception 'هذا المتجر غير متاح لاستقبال الطلبات حالياً.';
 end if;
 return new;
end;
$$;
drop trigger if exists orders_require_active_shop_subscription on public.orders;
create trigger orders_require_active_shop_subscription before insert on public.orders
for each row execute function public.enforce_order_shop_subscription();
revoke all on function public.enforce_order_shop_subscription() from public,anon,authenticated;

-- Additional validation and foreign-key indexes verified after initial application.

alter table public.shop_branch_requests
 alter column governorate_id set not null;

create index shop_subscriptions_root_history_idx on public.shop_subscriptions(root_shop_id);
create index shop_subscriptions_created_by_idx on public.shop_subscriptions(created_by);
create index shop_branch_requests_root_idx on public.shop_branch_requests(root_shop_id);
create index shop_branch_requests_governorate_idx on public.shop_branch_requests(governorate_id);
create index shop_branch_requests_reviewed_by_idx on public.shop_branch_requests(reviewed_by);
create index shop_branch_requests_created_shop_idx on public.shop_branch_requests(created_shop_id);

create or replace function public.protect_shop_fields()
returns trigger language plpgsql set search_path=''
as $$
declare v_parent public.shops%rowtype; v_root_name text;
begin
 if tg_op='INSERT' then
  if new.location is null or new.governorate_id is null
     or nullif(btrim(new.city),'') is null
     or nullif(btrim(new.address),'') is null then
   raise exception 'A governorate, city, detailed address, and confirmed map location are required';
  end if;
  if new.parent_shop_id is null then
   new.root_shop_id:=new.id;
  else
   if not private.is_admin() then raise exception 'Branch shops can only be created by an administrator after approval'; end if;
   select * into v_parent from public.shops s where s.id=new.parent_shop_id for key share;
   if not found or v_parent.parent_shop_id is not null then raise exception 'A branch must reference an existing root shop'; end if;
   new.owner_id:=v_parent.owner_id; new.root_shop_id:=v_parent.id; new.name:=v_parent.name; new.is_demo:=v_parent.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=false; new.status:='active'; new.owner_id:=(select auth.uid());
  end if;
 else
  if old.parent_shop_id is null then
   new.parent_shop_id:=null; new.root_shop_id:=old.id;
  else
   if new.parent_shop_id is distinct from old.parent_shop_id or new.root_shop_id is distinct from old.root_shop_id then
    raise exception 'A branch cannot be moved to another root shop';
   end if;
   select s.name into v_root_name from public.shops s where s.id=old.root_shop_id;
   new.name:=v_root_name; new.owner_id:=old.owner_id; new.is_demo:=old.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=old.is_verified; new.status:=old.status; new.owner_id:=old.owner_id;
  end if;
 end if;
 return new;
end;
$$;

-- Root suspension also suspends public visibility of every branch.

create or replace function private.shop_has_active_subscription(p_root_shop_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1
  from public.shops root
  join public.shop_subscriptions ss on ss.root_shop_id=root.id
  where root.id=p_root_shop_id
   and root.parent_shop_id is null
   and root.status='active'
   and not root.is_demo
   and ss.is_current
   and ss.status in ('trialing','active')
   and ss.starts_at<=now()
   and ss.ends_at>now()
 );
$$;
