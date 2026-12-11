create table if not exists public.order_status_history (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  old_status text,
  new_status text not null,
  note text,
  changed_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.order_status_history enable row level security;
grant select on public.order_status_history to authenticated;

create policy "Order participants can read status history"
on public.order_status_history for select to authenticated
using (
  exists (
    select 1 from public.orders o
    where o.id = order_id
      and (o.buyer_id = (select auth.uid()) or o.seller_id = (select auth.uid()) or (select private.is_admin()))
  )
);

create or replace function private.log_order_status_change()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.order_status_history(order_id, old_status, new_status, note, changed_by, created_at)
    values (new.id, null, new.status, nullif(new.customer_note, ''), auth.uid(), coalesce(new.created_at, now()));
  elsif new.status is distinct from old.status then
    insert into public.order_status_history(order_id, old_status, new_status, note, changed_by, created_at)
    values (new.id, old.status, new.status,
      case when new.merchant_note is distinct from old.merchant_note then nullif(new.merchant_note, '') else null end,
      auth.uid(), coalesce(new.status_updated_at, now()));
  end if;
  return new;
end;
$$;

revoke all on function private.log_order_status_change() from public, anon, authenticated;
create trigger trg_log_order_status_change
after insert or update of status on public.orders
for each row execute function private.log_order_status_change();

insert into public.order_status_history(order_id, old_status, new_status, note, changed_by, created_at)
select o.id, null, o.status, nullif(o.merchant_note, ''), null, coalesce(o.status_updated_at, o.updated_at, o.created_at)
from public.orders o
where not exists (select 1 from public.order_status_history h where h.order_id = o.id);
