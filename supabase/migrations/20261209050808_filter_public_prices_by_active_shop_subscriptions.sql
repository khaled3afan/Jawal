create or replace function public.get_public_product_price_summaries(p_product_ids uuid[])
returns table (product_id uuid, offers_count bigint, min_price_usd numeric)
language sql stable security definer set search_path = ''
as $function$
  select sp.product_id, count(distinct sp.shop_id)::bigint, min(sp.price)::numeric
  from public.shop_products sp join public.shops s on s.id = sp.shop_id
  where sp.product_id = any(coalesce(p_product_ids, array[]::uuid[]))
    and sp.is_active and sp.availability <> 'out_of_stock' and sp.currency = 'USD'
    and s.status = 'active' and not s.is_demo
    and private.shop_has_active_subscription(s.root_shop_id)
  group by sp.product_id;
$function$;
revoke all on function public.get_public_product_price_summaries(uuid[]) from public;
grant execute on function public.get_public_product_price_summaries(uuid[]) to anon, authenticated;

create or replace function public.get_public_shop_directory(p_lat double precision default null, p_lng double precision default null)
returns table (shop_id uuid, name text, description text, logo_url text, governorate_name text, city text, area text, address text, is_verified boolean, lat double precision, lng double precision, phone text, whatsapp text, distance_km numeric, opening_hours jsonb)
language sql stable set search_path = 'public', 'extensions'
as $function$
  with me as (select case when p_lat is null or p_lng is null then null else st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography end as pt)
  select s.id, s.name, s.description, s.logo_url, g.name_ar, s.city, s.area, s.address, s.is_verified,
    case when s.location is null then null else st_y(s.location::geometry) end,
    case when s.location is null then null else st_x(s.location::geometry) end,
    (select c.value from public.shop_contacts c where c.shop_id=s.id and c.type='phone' order by c.is_primary desc,c.created_at limit 1),
    (select c.value from public.shop_contacts c where c.shop_id=s.id and c.type='whatsapp' order by c.is_primary desc,c.created_at limit 1),
    case when p_lat is null or p_lng is null or s.location is null then null else round((st_distance(s.location,me.pt)/1000)::numeric,2) end,
    s.opening_hours
  from public.shops s left join public.governorates g on g.id=s.governorate_id cross join me
  where s.status='active' and not s.is_demo and private.shop_has_active_subscription(s.root_shop_id)
  order by case when p_lat is not null and p_lng is not null then st_distance(s.location,me.pt) end asc nulls last,s.name;
$function$;

create or replace function public.get_nearby_offers(
 p_product_id uuid,p_lat double precision default null,p_lng double precision default null,
 p_radius_km numeric default null,p_min_price numeric default null,p_max_price numeric default null,
 p_currency text default null,p_condition public.item_condition default null,
 p_in_stock_only boolean default false,p_sort text default 'distance',
 p_limit integer default 50,p_offset integer default 0
)
returns table (
 offer_id uuid,shop_id uuid,shop_name text,shop_logo_url text,is_verified boolean,
 variant_id uuid,variant_label text,price numeric,currency text,condition public.item_condition,
 availability public.availability_status,price_updated_at timestamptz,distance_km numeric,
 shop_lat double precision,shop_lng double precision,primary_phone text,whatsapp text
)
language sql stable set search_path = 'public','extensions'
as $function$
 with me as (select case when p_lat is null or p_lng is null then null else st_setsrid(st_makepoint(p_lng,p_lat),4326)::geography end as pt)
 select sp.id,s.id,s.name,s.logo_url,s.is_verified,sp.variant_id,v.label,sp.price,sp.currency,sp.condition,sp.availability,sp.price_updated_at,
  case when p_lat is null or p_lng is null or s.location is null then null else round((st_distance(s.location,me.pt)/1000)::numeric,2) end,
  case when s.location is null then null else st_y(s.location::geometry) end,
  case when s.location is null then null else st_x(s.location::geometry) end,
  (select c.value from public.shop_contacts c where c.shop_id=s.id and c.type='phone' order by c.is_primary desc,c.created_at limit 1),
  (select c.value from public.shop_contacts c where c.shop_id=s.id and c.type='whatsapp' order by c.is_primary desc,c.created_at limit 1)
 from public.shop_products sp join public.shops s on s.id=sp.shop_id
 left join public.product_variants v on v.id=sp.variant_id cross join me
 where sp.product_id=p_product_id and sp.is_active and sp.currency='USD'
  and s.status='active' and not s.is_demo and private.shop_has_active_subscription(s.root_shop_id)
  and (p_radius_km is null or (p_lat is not null and p_lng is not null and s.location is not null and st_dwithin(s.location,me.pt,p_radius_km*1000)))
  and (p_min_price is null or sp.price>=p_min_price) and (p_max_price is null or sp.price<=p_max_price)
  and (p_currency is null or sp.currency=p_currency) and (p_condition is null or sp.condition=p_condition)
  and (not p_in_stock_only or sp.availability<>'out_of_stock')
 order by case when p_sort='price' then sp.price end asc nulls last,
  case when p_lat is not null and p_lng is not null then st_distance(s.location,me.pt) end asc nulls last,s.name
 limit p_limit offset p_offset;
$function$;

create or replace function public.get_homepage_products(p_category_ids integer[],p_limit integer default 4)
returns table (product_id uuid,name text,model text,image_url text,brand_name text,category_id integer,category_name text,offers_count bigint,min_price_usd numeric)
language sql stable security definer set search_path = ''
as $function$
 select p.id,p.name,p.model,p.image_url,b.name,c.id,c.name_ar,count(distinct sp.shop_id)::bigint,min(sp.price)::numeric
 from public.products p join public.categories c on c.id=p.category_id
 left join public.brands b on b.id=p.brand_id
 left join public.shop_products sp on sp.product_id=p.id and sp.is_active=true
  and sp.availability<>'out_of_stock' and sp.currency='USD'
  and exists(select 1 from public.shops s where s.id=sp.shop_id and s.status='active' and not s.is_demo and private.shop_has_active_subscription(s.root_shop_id))
 where p.status='approved' and p.category_id=any(p_category_ids) and p.name not ilike '%تجريبي%'
 group by p.id,b.name,c.id,c.name_ar order by count(distinct sp.shop_id) desc,p.created_at desc
 limit greatest(1,least(coalesce(p_limit,4),12));
$function$;
grant execute on function public.get_homepage_products(integer[],integer) to anon,authenticated;
