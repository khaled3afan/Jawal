-- Limit public review visibility to fields used by the storefront.
REVOKE SELECT ON TABLE public.product_shop_reviews FROM anon, authenticated;
GRANT SELECT (shop_id, product_id, rating, comment, created_at)
  ON TABLE public.product_shop_reviews TO anon, authenticated;

-- Keep the public shop directory RPC working while removing internal ownership
-- and lifecycle metadata from direct anonymous table access.
REVOKE SELECT ON TABLE public.shops FROM anon;
GRANT SELECT (
  id, name, description, logo_url, governorate_id, city, area, address,
  is_verified, location, opening_hours, status, is_demo, root_shop_id
) ON TABLE public.shops TO anon;

-- Public storefront offer detail needs only these columns. Merchant/admin
-- authenticated access remains unchanged.
REVOKE SELECT ON TABLE public.shop_products FROM anon;
GRANT SELECT (
  id, shop_id, product_id, variant_id, price, currency, condition,
  availability, is_active, price_updated_at
) ON TABLE public.shop_products TO anon;
