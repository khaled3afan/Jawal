create table if not exists public.product_shop_reviews (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  order_item_id uuid references public.order_items(id) on delete cascade,
  reviewer_id uuid not null references auth.users(id) on delete restrict,
  shop_id uuid not null references public.shops(id) on delete restrict,
  product_id uuid references public.products(id) on delete set null,
  rating smallint not null check (rating between 1 and 5),
  comment text check (comment is null or char_length(comment) <= 500),
  created_at timestamptz not null default now(),
  constraint product_shop_reviews_target_check check (
    (product_id is null and order_item_id is null)
    or (product_id is not null and order_item_id is not null)
  )
);

create unique index if not exists product_shop_reviews_one_shop_review_per_order
  on public.product_shop_reviews(order_id) where product_id is null;
create unique index if not exists product_shop_reviews_one_product_review_per_item
  on public.product_shop_reviews(order_item_id) where product_id is not null;
create index if not exists product_shop_reviews_shop_created_idx
  on public.product_shop_reviews(shop_id, created_at desc);
create index if not exists product_shop_reviews_product_created_idx
  on public.product_shop_reviews(product_id, created_at desc) where product_id is not null;

alter table public.product_shop_reviews enable row level security;

drop policy if exists "Public can read published purchase reviews" on public.product_shop_reviews;
create policy "Public can read published purchase reviews"
  on public.product_shop_reviews for select to anon, authenticated
  using (true);

drop policy if exists "Buyers can review completed purchases" on public.product_shop_reviews;
create policy "Buyers can review completed purchases"
  on public.product_shop_reviews for insert to authenticated
  with check (
    reviewer_id = (select auth.uid())
    and exists (
      select 1 from public.orders o
      where o.id = product_shop_reviews.order_id
        and o.buyer_id = (select auth.uid())
        and o.shop_id = product_shop_reviews.shop_id
        and o.status = 'completed'
    )
    and (
      (product_shop_reviews.product_id is null and product_shop_reviews.order_item_id is null)
      or exists (
        select 1 from public.order_items oi
        where oi.id = product_shop_reviews.order_item_id
          and oi.order_id = product_shop_reviews.order_id
          and oi.product_id = product_shop_reviews.product_id
      )
    )
  );

grant select on public.product_shop_reviews to anon, authenticated;
grant insert on public.product_shop_reviews to authenticated;