create table if not exists public.email_outbox (
  id uuid primary key default gen_random_uuid(),
  event_type text not null check (event_type in ('order_completed','merchant_activated')),
  entity_id uuid not null,
  recipient text not null,
  payload jsonb not null default '{}'::jsonb,
  status text not null default 'pending' check (status in ('pending','sending','sent','failed')),
  attempts integer not null default 0 check (attempts >= 0),
  last_error text,
  resend_id text,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (event_type, entity_id)
);

alter table public.email_outbox enable row level security;
revoke all on public.email_outbox from anon, authenticated;

create or replace function private.queue_order_completed_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_shop_name text;
  v_items jsonb;
begin
  if old.status is distinct from new.status and new.status = 'completed' then
    select u.email into v_email from auth.users u where u.id = new.buyer_id;
    if nullif(btrim(v_email), '') is null then return new; end if;
    select s.name into v_shop_name from public.shops s where s.id = new.shop_id;
    select coalesce(jsonb_agg(jsonb_build_object('name', oi.product_name, 'variant', oi.variant_label, 'quantity', oi.quantity, 'line_total_usd', oi.line_total_usd) order by oi.created_at), '[]'::jsonb)
      into v_items from public.order_items oi where oi.order_id = new.id;
    insert into public.email_outbox(event_type, entity_id, recipient, payload)
    values ('order_completed', new.id, v_email, jsonb_build_object('order_code', new.order_code, 'shop_name', coalesce(v_shop_name, 'المتجر'), 'customer_name', new.customer_name, 'total_usd', new.total_usd, 'items', v_items))
    on conflict (event_type, entity_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_queue_order_completed_email on public.orders;
create trigger trg_queue_order_completed_email after update of status on public.orders
for each row execute function private.queue_order_completed_email();

create or replace function private.queue_merchant_activated_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_shop_name text;
  v_ends_at timestamptz;
begin
  if old.status is distinct from new.status and new.status = 'approved' and new.subscription_id is not null then
    select u.email into v_email from auth.users u where u.id = new.owner_id;
    if nullif(btrim(v_email), '') is null then return new; end if;
    select s.name into v_shop_name from public.shops s where s.id = new.root_shop_id;
    select ss.ends_at into v_ends_at from public.shop_subscriptions ss where ss.id = new.subscription_id;
    insert into public.email_outbox(event_type, entity_id, recipient, payload)
    values ('merchant_activated', new.id, v_email, jsonb_build_object('shop_name', coalesce(v_shop_name, 'متجرك'), 'plan_code', new.plan_code, 'ends_at', v_ends_at))
    on conflict (event_type, entity_id) do nothing;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_queue_merchant_activated_email on public.subscription_payment_requests;
create trigger trg_queue_merchant_activated_email after update of status on public.subscription_payment_requests
for each row execute function private.queue_merchant_activated_email();

comment on table public.email_outbox is 'Private transactional email queue. Rows are created only by trusted database triggers and processed by the email Edge Function.';
