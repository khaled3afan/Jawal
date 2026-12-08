
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  order_code text not null unique default ('JWS-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8))),
  buyer_id uuid not null references auth.users(id) on delete restrict,
  seller_id uuid not null references auth.users(id) on delete restrict,
  shop_id uuid not null references public.shops(id) on delete restrict,
  status text not null default 'pending'
    check (status in ('pending','accepted','preparing','ready','completed','rejected','cancelled')),
  customer_name text not null,
  customer_phone text not null,
  customer_note text,
  merchant_note text,
  total_usd numeric(12,2) not null check (total_usd > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  status_updated_at timestamptz not null default now(),
  constraint orders_distinct_buyer_seller check (buyer_id <> seller_id),
  constraint orders_customer_name_length check (char_length(customer_name) between 2 and 120),
  constraint orders_customer_phone_length check (char_length(customer_phone) between 5 and 30),
  constraint orders_customer_note_length check (customer_note is null or char_length(customer_note) <= 1000),
  constraint orders_merchant_note_length check (merchant_note is null or char_length(merchant_note) <= 1000)
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  offer_id uuid references public.shop_products(id) on delete set null,
  product_id uuid references public.products(id) on delete set null,
  variant_id uuid references public.product_variants(id) on delete set null,
  product_name text not null,
  variant_label text,
  quantity integer not null check (quantity between 1 and 20),
  unit_price_usd numeric(12,2) not null check (unit_price_usd > 0),
  line_total_usd numeric(12,2) not null check (line_total_usd > 0),
  created_at timestamptz not null default now()
);

create index orders_buyer_created_idx on public.orders (buyer_id, created_at desc);
create index orders_seller_status_created_idx on public.orders (seller_id, status, created_at desc);
create index order_items_order_id_idx on public.order_items (order_id);

alter table public.orders enable row level security;
alter table public.order_items enable row level security;

revoke all on table public.orders from anon, authenticated;
revoke all on table public.order_items from anon, authenticated;
grant select on table public.orders to authenticated;
grant select on table public.order_items to authenticated;

create policy orders_select_participants
on public.orders for select to authenticated
using (
  (select auth.uid()) = buyer_id
  or (select auth.uid()) = seller_id
  or (select private.is_admin())
);

create policy order_items_select_participants
on public.order_items for select to authenticated
using (
  exists (
    select 1
    from public.orders o
    where o.id = order_items.order_id
      and (
        (select auth.uid()) = o.buyer_id
        or (select auth.uid()) = o.seller_id
        or (select private.is_admin())
      )
  )
);

create or replace function public.place_shop_order(
  p_offer_id uuid,
  p_quantity integer default 1,
  p_customer_name text default null,
  p_customer_phone text default null,
  p_customer_note text default null
)
returns table(order_id uuid, order_code text)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer_id uuid := auth.uid();
  v_offer record;
  v_customer_name text := nullif(btrim(p_customer_name), '');
  v_customer_phone text := nullif(btrim(p_customer_phone), '');
  v_order_id uuid;
  v_order_code text;
begin
  if v_buyer_id is null then
    raise exception 'يجب تسجيل الدخول قبل إرسال الطلب.';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = v_buyer_id and p.account_type = 'customer'
  ) then
    raise exception 'هذه العملية متاحة لحسابات المستخدمين فقط.';
  end if;

  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'الكمية يجب أن تكون بين 1 و20.';
  end if;

  if v_customer_name is null or char_length(v_customer_name) < 2 or char_length(v_customer_name) > 120 then
    raise exception 'أدخل اسماً صحيحاً للتواصل.';
  end if;

  if v_customer_phone is null or char_length(v_customer_phone) < 5 or char_length(v_customer_phone) > 30 then
    raise exception 'أدخل رقم هاتف صحيحاً للتواصل.';
  end if;

  if p_customer_note is not null and char_length(p_customer_note) > 1000 then
    raise exception 'الملاحظة أطول من الحد المسموح.';
  end if;

  select
    sp.id as offer_id, sp.shop_id, sp.product_id, sp.variant_id, sp.price,
    sp.availability, sp.is_active, pr.name as product_name, pv.label as variant_label,
    s.owner_id as seller_id, s.status as shop_status, s.is_demo,
    pr.status as product_status, seller_profile.account_type as seller_account_type
  into v_offer
  from public.shop_products sp
  join public.shops s on s.id = sp.shop_id
  join public.products pr on pr.id = sp.product_id
  left join public.product_variants pv on pv.id = sp.variant_id
  left join public.profiles seller_profile on seller_profile.id = s.owner_id
  where sp.id = p_offer_id
  for update of sp;

  if not found then
    raise exception 'العرض الذي اخترته لم يعد موجوداً.';
  end if;

  if not v_offer.is_active
     or v_offer.availability = 'out_of_stock'
     or v_offer.shop_status <> 'active'
     or v_offer.is_demo
     or v_offer.product_status <> 'approved'
     or v_offer.seller_account_type <> 'merchant' then
    raise exception 'هذا العرض غير متاح للطلب حالياً.';
  end if;

  if v_offer.seller_id = v_buyer_id then
    raise exception 'لا يمكنك إرسال طلب إلى متجرك الخاص.';
  end if;

  insert into public.orders (
    buyer_id, seller_id, shop_id, customer_name, customer_phone,
    customer_note, total_usd
  )
  values (
    v_buyer_id, v_offer.seller_id, v_offer.shop_id, v_customer_name,
    v_customer_phone, nullif(btrim(p_customer_note), ''),
    round(v_offer.price * p_quantity, 2)
  )
  returning id, public.orders.order_code into v_order_id, v_order_code;

  insert into public.order_items (
    order_id, offer_id, product_id, variant_id, product_name,
    variant_label, quantity, unit_price_usd, line_total_usd
  )
  values (
    v_order_id, v_offer.offer_id, v_offer.product_id, v_offer.variant_id,
    v_offer.product_name, v_offer.variant_label, p_quantity,
    v_offer.price, round(v_offer.price * p_quantity, 2)
  );

  return query select v_order_id, v_order_code;
end;
$function$;

create or replace function public.merchant_update_shop_order(
  p_order_id uuid,
  p_new_status text,
  p_merchant_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.seller_id <> auth.uid() then
    raise exception 'الطلب غير موجود أو لا تملك صلاحية إدارته.';
  end if;

  if not (
    (v_order.status = 'pending' and p_new_status in ('accepted','rejected'))
    or (v_order.status = 'accepted' and p_new_status = 'preparing')
    or (v_order.status = 'preparing' and p_new_status = 'ready')
    or (v_order.status = 'ready' and p_new_status = 'completed')
  ) then
    raise exception 'لا يمكن الانتقال من حالة % إلى الحالة المطلوبة.', v_order.status;
  end if;

  if p_merchant_note is not null and char_length(p_merchant_note) > 1000 then
    raise exception 'ملاحظة التاجر أطول من الحد المسموح.';
  end if;

  update public.orders
  set status = p_new_status,
      merchant_note = case when p_merchant_note is null then merchant_note else nullif(btrim(p_merchant_note), '') end,
      updated_at = now(),
      status_updated_at = now()
  where id = p_order_id;
end;
$function$;

create or replace function public.customer_cancel_shop_order(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.buyer_id <> auth.uid() then
    raise exception 'الطلب غير موجود أو لا تملك صلاحية إلغائه.';
  end if;

  if v_order.status <> 'pending' then
    raise exception 'يمكن إلغاء الطلب قبل موافقة المتجر فقط.';
  end if;

  update public.orders
  set status = 'cancelled', updated_at = now(), status_updated_at = now()
  where id = p_order_id;
end;
$function$;

revoke all on function public.place_shop_order(uuid, integer, text, text, text) from public, anon, authenticated;
revoke all on function public.merchant_update_shop_order(uuid, text, text) from public, anon, authenticated;
revoke all on function public.customer_cancel_shop_order(uuid) from public, anon, authenticated;
grant execute on function public.place_shop_order(uuid, integer, text, text, text) to authenticated;
grant execute on function public.merchant_update_shop_order(uuid, text, text) to authenticated;
grant execute on function public.customer_cancel_shop_order(uuid) to authenticated;

comment on table public.orders is 'Customer requests to a specific shop; no in-app payment is performed.';
comment on table public.order_items is 'Immutable product and price snapshots captured when an order is placed.';
