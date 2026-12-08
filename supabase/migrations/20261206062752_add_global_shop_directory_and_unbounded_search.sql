-- Allow the product and offer search RPCs to return every public offer when no radius is supplied.
CREATE OR REPLACE FUNCTION public.get_nearby_products(
  p_lat double precision DEFAULT NULL,
  p_lng double precision DEFAULT NULL,
  p_radius_km numeric DEFAULT NULL,
  p_category_id integer DEFAULT NULL,
  p_brand_id integer DEFAULT NULL,
  p_search text DEFAULT NULL,
  p_limit integer DEFAULT 50,
  p_offset integer DEFAULT 0
)
RETURNS TABLE(
  product_id uuid, name text, brand_name text, image_url text, category_id integer,
  offers_count bigint, min_price_syp numeric, min_price_usd numeric, nearest_km numeric
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT p.id, p.name, b.name, p.image_url, p.category_id, count(*),
    min(sp.price) FILTER (WHERE sp.currency = 'SYP'),
    min(sp.price) FILTER (WHERE sp.currency = 'USD'),
    CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE round((min(st_distance(s.location, me.pt)) / 1000)::numeric, 2) END
  FROM products p
  JOIN shop_products sp ON sp.product_id = p.id
  JOIN shops s ON s.id = sp.shop_id
  LEFT JOIN brands b ON b.id = p.brand_id
  CROSS JOIN me
  WHERE p.status = 'approved' AND sp.is_active AND s.status = 'active'
    AND (p_radius_km IS NULL OR (p_lat IS NOT NULL AND p_lng IS NOT NULL AND s.location IS NOT NULL AND st_dwithin(s.location, me.pt, p_radius_km * 1000)))
    AND (p_category_id IS NULL OR p.category_id = p_category_id OR p.category_id IN (SELECT c.id FROM categories c WHERE c.parent_id = p_category_id))
    AND (p_brand_id IS NULL OR p.brand_id = p_brand_id)
    AND (p_search IS NULL OR p.name ILIKE '%' || p_search || '%')
  GROUP BY p.id, b.name
  ORDER BY min(st_distance(s.location, me.pt)) ASC NULLS LAST, p.name
  LIMIT p_limit OFFSET p_offset;
$function$;

CREATE OR REPLACE FUNCTION public.get_nearby_offers(
  p_product_id uuid, p_lat double precision DEFAULT NULL, p_lng double precision DEFAULT NULL,
  p_radius_km numeric DEFAULT NULL, p_min_price numeric DEFAULT NULL, p_max_price numeric DEFAULT NULL,
  p_currency text DEFAULT NULL, p_condition public.item_condition DEFAULT NULL,
  p_in_stock_only boolean DEFAULT false, p_sort text DEFAULT 'distance',
  p_limit integer DEFAULT 50, p_offset integer DEFAULT 0
)
RETURNS TABLE(
  offer_id uuid, shop_id uuid, shop_name text, shop_logo_url text, is_verified boolean,
  variant_id uuid, variant_label text, price numeric, currency text,
  condition public.item_condition, availability public.availability_status,
  price_updated_at timestamptz, distance_km numeric, shop_lat double precision,
  shop_lng double precision, primary_phone text, whatsapp text
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT sp.id, s.id, s.name, s.logo_url, s.is_verified,
    sp.variant_id, v.label, sp.price, sp.currency, sp.condition, sp.availability,
    sp.price_updated_at,
    CASE WHEN p_lat IS NULL OR p_lng IS NULL OR s.location IS NULL THEN NULL ELSE round((st_distance(s.location, me.pt) / 1000)::numeric, 2) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_y(s.location::geometry) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_x(s.location::geometry) END,
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'phone' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'whatsapp' ORDER BY c.is_primary DESC, c.created_at LIMIT 1)
  FROM shop_products sp JOIN shops s ON s.id = sp.shop_id
  LEFT JOIN product_variants v ON v.id = sp.variant_id CROSS JOIN me
  WHERE sp.product_id = p_product_id AND sp.is_active AND s.status = 'active'
    AND (p_radius_km IS NULL OR (p_lat IS NOT NULL AND p_lng IS NOT NULL AND s.location IS NOT NULL AND st_dwithin(s.location, me.pt, p_radius_km * 1000)))
    AND (p_min_price IS NULL OR sp.price >= p_min_price)
    AND (p_max_price IS NULL OR sp.price <= p_max_price)
    AND (p_currency IS NULL OR sp.currency = p_currency)
    AND (p_condition IS NULL OR sp.condition = p_condition)
    AND (NOT p_in_stock_only OR sp.availability <> 'out_of_stock')
  ORDER BY CASE WHEN p_sort = 'price' THEN sp.price END ASC NULLS LAST,
    CASE WHEN p_lat IS NOT NULL AND p_lng IS NOT NULL THEN st_distance(s.location, me.pt) END ASC NULLS LAST, s.name
  LIMIT p_limit OFFSET p_offset;
$function$;

CREATE OR REPLACE FUNCTION public.get_public_shop_directory(p_lat double precision DEFAULT NULL, p_lng double precision DEFAULT NULL)
RETURNS TABLE(
  shop_id uuid, name text, description text, logo_url text, governorate_name text,
  city text, area text, address text, is_verified boolean, lat double precision,
  lng double precision, phone text, whatsapp text, distance_km numeric, opening_hours jsonb
)
LANGUAGE sql STABLE SECURITY INVOKER
SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT s.id, s.name, s.description, s.logo_url, g.name_ar, s.city, s.area, s.address,
    s.is_verified,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_y(s.location::geometry) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_x(s.location::geometry) END,
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'phone' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'whatsapp' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    CASE WHEN p_lat IS NULL OR p_lng IS NULL OR s.location IS NULL THEN NULL ELSE round((st_distance(s.location, me.pt) / 1000)::numeric, 2) END,
    s.opening_hours
  FROM shops s LEFT JOIN governorates g ON g.id = s.governorate_id CROSS JOIN me
  WHERE s.status = 'active' AND NOT s.is_demo
  ORDER BY CASE WHEN p_lat IS NOT NULL AND p_lng IS NOT NULL THEN st_distance(s.location, me.pt) END ASC NULLS LAST, s.name;
$function$;

REVOKE ALL ON FUNCTION public.get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) TO anon, authenticated;
REVOKE ALL ON FUNCTION public.get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,public.item_condition,boolean,text,integer,integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,public.item_condition,boolean,text,integer,integer) TO anon, authenticated;
REVOKE ALL ON FUNCTION public.get_public_shop_directory(double precision,double precision) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_public_shop_directory(double precision,double precision) TO anon, authenticated;
