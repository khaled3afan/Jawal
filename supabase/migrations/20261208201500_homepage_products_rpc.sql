create or replace function public.get_homepage_products(
  p_category_ids integer[],
  p_limit integer default 4
)
returns table (
  product_id uuid,
  name text,
  model text,
  image_url text,
  brand_name text,
  category_id integer,
  category_name text,
  offers_count bigint,
  min_price_usd numeric
)
language sql
stable
security definer
set search_path = public
as $function$
  select
    p.id as product_id,
    p.name,
    p.model,
    p.image_url,
    b.name as brand_name,
    c.id as category_id,
    c.name_ar as category_name,
    count(sp.id)::bigint as offers_count,
    min(sp.price)::numeric as min_price_usd
  from public.products p
  join public.categories c on c.id = p.category_id
  left join public.brands b on b.id = p.brand_id
  left join public.shop_products sp
    on sp.product_id = p.id
   and sp.is_active = true
   and sp.availability <> 'out_of_stock'
   and sp.currency = 'USD'
  where p.status = 'approved'
    and p.category_id = any(p_category_ids)
    and p.name not ilike '%تجريبي%'
  group by p.id, b.name, c.id, c.name_ar
  order by count(sp.id) desc, p.created_at desc
  limit greatest(1, least(coalesce(p_limit, 4), 12));
$function$;

grant execute on function public.get_homepage_products(integer[], integer) to anon, authenticated;
