-- The table already has RLS policies limiting visible rows.
-- Grant only the SELECT privilege required by customer order history
-- and public purchase-review display.
grant select on table public.product_shop_reviews to anon, authenticated;
