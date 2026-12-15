revoke select on table public.product_shop_reviews from public, anon, authenticated;
grant select (id,shop_id,product_id,rating,comment,created_at)
  on table public.product_shop_reviews to anon, authenticated;

create or replace function public.get_my_order_reviews(p_order_ids uuid[])
returns table(order_id uuid,order_item_id uuid,product_id uuid,rating smallint)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'يجب تسجيل الدخول.'; end if;
  if coalesce(cardinality(p_order_ids),0) > 100 then
    raise exception 'عدد الطلبات المطلوب كبير جداً.';
  end if;
  return query
    select r.order_id,r.order_item_id,r.product_id,r.rating
    from public.product_shop_reviews r
    where r.reviewer_id = auth.uid()
      and r.order_id = any(coalesce(p_order_ids,'{}'::uuid[]));
end;
$$;
revoke all on function public.get_my_order_reviews(uuid[]) from public, anon;
grant execute on function public.get_my_order_reviews(uuid[]) to authenticated;

create or replace function public.admin_list_reviews()
returns table(
  id uuid,
  order_id uuid,
  reviewer_id uuid,
  shop_id uuid,
  product_id uuid,
  rating smallint,
  comment text,
  moderation_status text,
  moderation_note text,
  created_at timestamptz,
  shop_name text,
  product_name text
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  return query
    select r.id,r.order_id,r.reviewer_id,r.shop_id,r.product_id,r.rating,
           r.comment,r.moderation_status,r.moderation_note,r.created_at,
           s.name,p.name
    from public.product_shop_reviews r
    left join public.shops s on s.id=r.shop_id
    left join public.products p on p.id=r.product_id
    order by r.created_at desc
    limit 500;
end;
$$;
revoke all on function public.admin_list_reviews() from public, anon;
grant execute on function public.admin_list_reviews() to authenticated;
