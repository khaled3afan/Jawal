-- Read-only smoke checks for the current Jawal Syria database.
-- Run in Supabase SQL Editor after applying migrations.

do $$
declare
  v_unprotected_tables integer;
begin
  select count(*) into v_unprotected_tables
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public'
    and c.relkind = 'r'
    and not c.relrowsecurity;

  if v_unprotected_tables > 0 then
    raise exception 'RLS is disabled on % public tables', v_unprotected_tables;
  end if;

  if exists (
    select 1 from public.shop_products
    where currency <> 'USD' or price is null or price <= 0
  ) then
    raise exception 'Found a shop offer with an invalid stored currency or price';
  end if;

  if not exists (
    select 1 from storage.buckets
    where id = 'product-images'
      and public = true
      and file_size_limit = 5242880
  ) then
    raise exception 'Product image bucket is missing or has unexpected settings';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'profiles_account_type_immutable'
      and not tgisinternal
  ) then
    raise exception 'Profile account type protection trigger is missing';
  end if;

  if not exists (
    select 1 from pg_trigger
    where tgname = 'shop_products_touch'
      and not tgisinternal
  ) then
    raise exception 'Shop product pricing trigger is missing';
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'order_items_offer_id_idx'
  ) or not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'order_items_product_id_idx'
  ) or not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'order_items_variant_id_idx'
  ) or not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'orders_shop_id_idx'
  ) or not exists (
    select 1 from pg_indexes
    where schemaname = 'public'
      and indexname = 'shop_products_variant_product_idx'
  ) then
    raise exception 'One or more foreign-key indexes are missing';
  end if;
end;
$$;

select
  (select count(*) from information_schema.tables
   where table_schema = 'public' and table_type = 'BASE TABLE') as public_tables,
  (select count(*) from pg_policies where schemaname = 'public') as public_rls_policies,
  (select count(*) from public.products where status = 'approved') as approved_products,
  (select count(*) from public.shop_products where is_active) as active_offers,
  (select count(*) from storage.objects where bucket_id = 'product-images') as stored_product_images;
