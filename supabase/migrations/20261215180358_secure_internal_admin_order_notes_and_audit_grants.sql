create table if not exists public.admin_order_notes (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  note text not null check (char_length(btrim(note)) between 3 and 1000),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);
create index if not exists admin_order_notes_order_created_idx
  on public.admin_order_notes(order_id,created_at desc);
alter table public.admin_order_notes enable row level security;
drop policy if exists "Admins can read internal order notes" on public.admin_order_notes;
create policy "Admins can read internal order notes"
  on public.admin_order_notes for select to authenticated
  using ((select private.is_admin()));
revoke all on public.admin_order_notes from public, anon, authenticated, service_role;
grant select on public.admin_order_notes to authenticated;

alter table public.orders drop column if exists admin_note;

revoke all on public.product_shop_review_reports from public, anon, authenticated, service_role;
grant select, insert on public.product_shop_review_reports to authenticated;

revoke all on public.admin_audit_logs from public, anon, authenticated, service_role;
grant select on public.admin_audit_logs to authenticated;
grant insert on public.admin_audit_logs to service_role;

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

  insert into public.admin_order_notes(order_id,note,created_by)
  values(p_order_id,btrim(p_admin_note),auth.uid());

  if p_action = 'cancel' then
    if v_order.status in ('completed','rejected','cancelled') then
      raise exception 'لا يمكن إلغاء طلب نهائي الحالة.';
    end if;
    update public.orders
      set status = 'cancelled',
          updated_at = now(),
          status_updated_at = now()
    where id = p_order_id;
  end if;
end;
$$;
revoke all on function public.admin_update_shop_order(uuid,text,text) from public, anon;
grant execute on function public.admin_update_shop_order(uuid,text,text) to authenticated;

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
      'comment','details','note','email','phone','location','preferred_latitude',
      'preferred_longitude','logo_url','image_url'
    ];
  end if;
  if tg_op in ('INSERT','UPDATE') then
    v_new := to_jsonb(new) - array[
      'customer_name','customer_phone','customer_note','merchant_note',
      'comment','details','note','email','phone','location','preferred_latitude',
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

drop trigger if exists trg_admin_audit_log on public.admin_order_notes;
create trigger trg_admin_audit_log
after insert or update or delete on public.admin_order_notes
for each row execute function private.capture_admin_audit_log();
