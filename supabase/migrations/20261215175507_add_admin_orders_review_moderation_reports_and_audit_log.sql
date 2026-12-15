alter table public.orders
  add column if not exists admin_note text
  check (admin_note is null or char_length(admin_note) <= 1000);

alter table public.product_shop_reviews
  add column if not exists moderation_status text not null default 'published'
    check (moderation_status in ('published','hidden')),
  add column if not exists moderation_note text
    check (moderation_note is null or char_length(moderation_note) <= 500),
  add column if not exists moderated_by uuid references auth.users(id) on delete set null,
  add column if not exists moderated_at timestamptz;

drop policy if exists "Public can read published purchase reviews" on public.product_shop_reviews;
create policy "Public can read published purchase reviews"
  on public.product_shop_reviews for select to anon, authenticated
  using (
    moderation_status = 'published'
    or reviewer_id = (select auth.uid())
    or (select private.is_admin())
  );

create table if not exists public.product_shop_review_reports (
  id uuid primary key default gen_random_uuid(),
  review_id uuid not null references public.product_shop_reviews(id) on delete cascade,
  reporter_id uuid not null references auth.users(id) on delete restrict,
  reason text not null check (reason in ('spam','abuse','false_information','conflict_of_interest','other')),
  details text check (details is null or char_length(details) <= 1000),
  status text not null default 'pending' check (status in ('pending','resolved','dismissed')),
  admin_note text check (admin_note is null or char_length(admin_note) <= 1000),
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint product_shop_review_reports_one_per_user unique (review_id, reporter_id)
);
create index if not exists product_shop_review_reports_status_created_idx
  on public.product_shop_review_reports(status, created_at desc);
create index if not exists product_shop_reviews_moderation_created_idx
  on public.product_shop_reviews(moderation_status, created_at desc);

alter table public.product_shop_review_reports enable row level security;
drop policy if exists "Users can submit review reports" on public.product_shop_review_reports;
create policy "Users can submit review reports"
  on public.product_shop_review_reports for insert to authenticated
  with check (
    reporter_id = (select auth.uid())
    and exists (
      select 1 from public.product_shop_reviews r
      where r.id = review_id
        and r.moderation_status = 'published'
        and r.reviewer_id <> (select auth.uid())
    )
  );
drop policy if exists "Users and admins can read review reports" on public.product_shop_review_reports;
create policy "Users and admins can read review reports"
  on public.product_shop_review_reports for select to authenticated
  using (reporter_id = (select auth.uid()) or (select private.is_admin()));
grant select, insert on public.product_shop_review_reports to authenticated;

create table if not exists public.admin_audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  entity_table text not null,
  entity_id text,
  old_data jsonb,
  new_data jsonb,
  created_at timestamptz not null default now()
);
create index if not exists admin_audit_logs_created_idx
  on public.admin_audit_logs(created_at desc);
create index if not exists admin_audit_logs_actor_created_idx
  on public.admin_audit_logs(actor_id, created_at desc);
create index if not exists admin_audit_logs_entity_idx
  on public.admin_audit_logs(entity_table, entity_id, created_at desc);
alter table public.admin_audit_logs enable row level security;
drop policy if exists "Admins can read audit logs" on public.admin_audit_logs;
create policy "Admins can read audit logs"
  on public.admin_audit_logs for select to authenticated
  using ((select private.is_admin()));
grant select on public.admin_audit_logs to authenticated;

create or replace function private.capture_admin_audit_log()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_entity_id text;
begin
  if auth.uid() is null or not private.is_admin() then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op in ('UPDATE','DELETE') then
    v_old := to_jsonb(old) - array[
      'customer_name','customer_phone','customer_note','merchant_note',
      'comment','details','email','phone','location','preferred_latitude',
      'preferred_longitude','logo_url','image_url'
    ];
  end if;
  if tg_op in ('INSERT','UPDATE') then
    v_new := to_jsonb(new) - array[
      'customer_name','customer_phone','customer_note','merchant_note',
      'comment','details','email','phone','location','preferred_latitude',
      'preferred_longitude','logo_url','image_url'
    ];
  end if;
  v_entity_id := coalesce(v_new->>'id',v_old->>'id',v_new->>'user_id',v_old->>'user_id',
                          v_new->>'product_id',v_old->>'product_id');

  insert into public.admin_audit_logs(actor_id,action,entity_table,entity_id,old_data,new_data)
  values(auth.uid(),tg_op,tg_table_name,v_entity_id,v_old,v_new);

  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$$;
revoke all on function private.capture_admin_audit_log() from public, anon, authenticated;

do $$
declare
  v_table text;
begin
  foreach v_table in array array[
    'orders','product_shop_reviews','product_shop_review_reports','shops','products',
    'exchange_rates','merchant_applications','product_requests',
    'subscription_payment_requests','shop_branch_requests','shop_subscriptions','admins'
  ] loop
    execute format('drop trigger if exists trg_admin_audit_log on public.%I',v_table);
    execute format(
      'create trigger trg_admin_audit_log after insert or update or delete on public.%I for each row execute function private.capture_admin_audit_log()',
      v_table
    );
  end loop;
end;
$$;

create or replace function public.admin_update_shop_order(
  p_order_id uuid,
  p_action text,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  if p_action not in ('cancel','note') then
    raise exception 'invalid admin order action';
  end if;
  if p_admin_note is null or char_length(btrim(p_admin_note)) < 3 or char_length(p_admin_note) > 1000 then
    raise exception 'اكتب ملاحظة إدارية واضحة لا تقل عن 3 أحرف ولا تتجاوز 1000 حرف.';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then raise exception 'order not found'; end if;

  if p_action = 'cancel' then
    if v_order.status in ('completed','rejected','cancelled') then
      raise exception 'لا يمكن إلغاء طلب نهائي الحالة.';
    end if;
    update public.orders
      set status = 'cancelled',
          admin_note = btrim(p_admin_note),
          updated_at = now(),
          status_updated_at = now()
    where id = p_order_id;
  else
    update public.orders
      set admin_note = btrim(p_admin_note),
          updated_at = now()
    where id = p_order_id;
  end if;
end;
$$;
revoke all on function public.admin_update_shop_order(uuid,text,text) from public, anon;
grant execute on function public.admin_update_shop_order(uuid,text,text) to authenticated;

create or replace function public.admin_set_review_moderation(
  p_review_id uuid,
  p_status text,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
  if p_status not in ('published','hidden') then raise exception 'invalid moderation status'; end if;
  if p_note is not null and char_length(p_note) > 500 then raise exception 'moderation note is too long'; end if;

  update public.product_shop_reviews
    set moderation_status = p_status,
        moderation_note = nullif(btrim(p_note),''),
        moderated_by = auth.uid(),
        moderated_at = now()
  where id = p_review_id;
  if not found then raise exception 'review not found'; end if;
end;
$$;
revoke all on function public.admin_set_review_moderation(uuid,text,text) from public, anon;
grant execute on function public.admin_set_review_moderation(uuid,text,text) to authenticated;

create or replace function public.admin_review_review_report(
  p_report_id uuid,
  p_action text,
  p_admin_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
  if p_action not in ('resolved','dismissed') then raise exception 'invalid report action'; end if;
  if p_admin_note is not null and char_length(p_admin_note) > 1000 then raise exception 'admin note is too long'; end if;

  select status into v_status from public.product_shop_review_reports where id = p_report_id for update;
  if not found then raise exception 'report not found'; end if;
  if v_status <> 'pending' then raise exception 'report has already been reviewed'; end if;

  update public.product_shop_review_reports
    set status = p_action,
        admin_note = nullif(btrim(p_admin_note),''),
        reviewed_by = auth.uid(),
        reviewed_at = now()
  where id = p_report_id;
end;
$$;
revoke all on function public.admin_review_review_report(uuid,text,text) from public, anon;
grant execute on function public.admin_review_review_report(uuid,text,text) to authenticated;
