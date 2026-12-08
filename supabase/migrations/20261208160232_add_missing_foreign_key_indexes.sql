-- Index foreign-key columns used by order history and variant joins.
create index if not exists order_items_offer_id_idx
  on public.order_items (offer_id);
create index if not exists order_items_product_id_idx
  on public.order_items (product_id);
create index if not exists order_items_variant_id_idx
  on public.order_items (variant_id);
create index if not exists orders_shop_id_idx
  on public.orders (shop_id);
create index if not exists shop_products_variant_product_idx
  on public.shop_products (variant_id, product_id);