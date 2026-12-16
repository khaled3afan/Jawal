create or replace function public.admin_get_operational_reports(
  p_from timestamptz,
  p_to timestamptz
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_result jsonb;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  if p_from is null or p_to is null or p_from >= p_to or p_to - p_from > interval '3 years' then
    raise exception 'invalid report date range';
  end if;

  select jsonb_build_object(
    'period', jsonb_build_object('from',p_from,'to',p_to),
    'summary', jsonb_build_object(
      'new_customers',(select count(*) from public.profiles p where p.account_type='customer' and p.created_at>=p_from and p.created_at<p_to),
      'new_merchants',(select count(*) from public.profiles p where p.account_type='merchant' and p.created_at>=p_from and p.created_at<p_to),
      'shops_created',(select count(*) from public.shops s where not s.is_demo and s.created_at>=p_from and s.created_at<p_to),
      'active_shops',(select count(*) from public.shops s where not s.is_demo and s.status='active'),
      'products_created',(select count(*) from public.products p where p.created_at>=p_from and p.created_at<p_to),
      'offers_created',(select count(*) from public.shop_products o join public.shops s on s.id=o.shop_id where not s.is_demo and o.created_at>=p_from and o.created_at<p_to),
      'orders_count',(select count(*) from public.orders o join public.shops s on s.id=o.shop_id where not s.is_demo and o.created_at>=p_from and o.created_at<p_to),
      'orders_value_usd',(select coalesce(sum(o.total_usd),0) from public.orders o join public.shops s on s.id=o.shop_id where not s.is_demo and o.created_at>=p_from and o.created_at<p_to),
      'completed_orders',(select count(*) from public.orders o join public.shops s on s.id=o.shop_id where not s.is_demo and o.status='completed' and o.created_at>=p_from and o.created_at<p_to),
      'pending_orders',(select count(*) from public.orders o join public.shops s on s.id=o.shop_id where not s.is_demo and o.status='pending' and o.created_at>=p_from and o.created_at<p_to)
    ),
    'orders_by_status', coalesce((
      select jsonb_agg(jsonb_build_object('status',x.status,'count',x.total) order by x.total desc)
      from (select o.status,count(*) total from public.orders o join public.shops s on s.id=o.shop_id
            where not s.is_demo and o.created_at>=p_from and o.created_at<p_to group by o.status) x
    ),'[]'::jsonb),
    'orders', coalesce((
      select jsonb_agg(jsonb_build_object('order_code',o.order_code,'created_at',o.created_at,'shop_name',s.name,
        'customer_name',o.customer_name,'status',o.status,'total_usd',o.total_usd)
        order by o.created_at desc)
      from (select * from public.orders where created_at>=p_from and created_at<p_to order by created_at desc limit 500) o
      join public.shops s on s.id=o.shop_id where not s.is_demo
    ),'[]'::jsonb),
    'shops', coalesce((
      select jsonb_agg(jsonb_build_object('name',s.name,'owner_name',coalesce(p.display_name,''),
        'city',coalesce(s.city,''),'area',coalesce(s.area,''),'status',s.status,'created_at',s.created_at,
        'offers_count',(select count(*) from public.shop_products sp where sp.shop_id=s.id and sp.is_active),
        'orders_count',(select count(*) from public.orders o where o.shop_id=s.id and o.created_at>=p_from and o.created_at<p_to))
        order by s.created_at desc)
      from (select * from public.shops where not is_demo and created_at>=p_from and created_at<p_to order by created_at desc limit 500) s
      left join public.profiles p on p.id=s.owner_id
    ),'[]'::jsonb),
    'products_by_category', coalesce((
      select jsonb_agg(jsonb_build_object('category',c.name_ar,'products_count',x.total) order by x.total desc)
      from (select pr.category_id,count(*) total from public.products pr where pr.created_at>=p_from and pr.created_at<p_to group by pr.category_id) x
      left join public.categories c on c.id=x.category_id
    ),'[]'::jsonb),
    'users', coalesce((
      select jsonb_agg(jsonb_build_object('display_name',coalesce(p.display_name,''),'account_type',p.account_type,'created_at',p.created_at)
        order by p.created_at desc)
      from (select * from public.profiles where created_at>=p_from and created_at<p_to order by created_at desc limit 500) p
    ),'[]'::jsonb),
    'product_requests', coalesce((
      select jsonb_agg(jsonb_build_object('status',x.status,'count',x.total) order by x.total desc)
      from (select status,count(*) total from public.product_requests where created_at>=p_from and created_at<p_to group by status) x
    ),'[]'::jsonb)
  ) into v_result;
  return v_result;
end;
$function$;

revoke all on function public.admin_get_operational_reports(timestamptz,timestamptz) from public, anon;
grant execute on function public.admin_get_operational_reports(timestamptz,timestamptz) to authenticated;

create or replace function public.admin_get_finance_report(
  p_from timestamptz,
  p_to timestamptz
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare v_result jsonb;
begin
  if auth.uid() is null or not private.is_primary_admin() then
    raise exception 'not authorized';
  end if;
  if p_from is null or p_to is null or p_from >= p_to or p_to - p_from > interval '3 years' then
    raise exception 'invalid report date range';
  end if;

  select jsonb_build_object(
    'period',jsonb_build_object('from',p_from,'to',p_to),
    'summary',jsonb_build_object(
      'received_syp',coalesce(sum(t.amount_syp),0),
      'payments_count',count(t.id),
      'pending_payment_count',(select count(*) from public.subscription_payment_requests r join public.shops s on s.id=r.root_shop_id where r.status in ('pending_review','pending_contact') and not s.is_demo)
    ),
    'payments',coalesce(jsonb_agg(jsonb_build_object(
      'paid_at',t.paid_at,'shop_name',s.name,'merchant_name',coalesce(p.display_name,''),
      'plan_code',t.plan_code,'payment_method',t.payment_method,'amount_syp',t.amount_syp,
      'transaction_reference',t.transaction_reference
    ) order by t.paid_at desc) filter(where t.id is not null),'[]'::jsonb)
  ) into v_result
  from public.subscription_payment_transactions t
  join public.shops s on s.id=t.root_shop_id
  left join public.profiles p on p.id=t.owner_id
  where not s.is_demo and not t.is_test and t.paid_at>=p_from and t.paid_at<p_to;

  return v_result;
end;
$function$;

revoke all on function public.admin_get_finance_report(timestamptz,timestamptz) from public, anon;
grant execute on function public.admin_get_finance_report(timestamptz,timestamptz) to authenticated;
