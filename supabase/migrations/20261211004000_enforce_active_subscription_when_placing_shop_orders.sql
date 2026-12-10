create or replace function public.place_shop_order(
  p_offer_id uuid,
  p_quantity integer default 1,
  p_customer_name text default null,
  p_customer_phone text default null,
  p_customer_note text default null
)
returns table(order_id uuid, order_code text)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_buyer_id uuid := auth.uid();
  v_offer record;
  v_customer_name text := nullif(btrim(p_customer_name), '');
  v_customer_phone text := nullif(btrim(p_customer_phone), '');
  v_order_id uuid;
  v_order_code text;
begin
  if v_buyer_id is null then
    raise exception 'يجب تسجيل الدخول قبل إرسال الطلب.';
  end if;
  if not exists (select 1 from public.profiles p where p.id = v_buyer_id and p.account_type = 'customer') then
    raise exception 'هذه العملية متاحة لحسابات المستخدمين فقط.';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'الكمية يجب أن تكون بين 1 و20.';
  end if;
  if v_customer_name is null or char_length(v_customer_name) < 2 or char_length(v_customer_name) > 120 then
    raise exception 'أدخل اسماً صحيحاً للتواصل.';
  end if;
  if v_customer_phone is null or char_length(v_customer_phone) < 5 or char_length(v_customer_phone) > 30 then
    raise exception 'أدخل رقم هاتف صحيحاً للتواصل.';
  end if;
  if p_customer_note is not null and char_length(p_customer_note) > 1000 then
    raise exception 'الملاحظة أطول من الحد المسموح.';
  end if;

  select sp.id as offer_id, sp.shop_id, sp.product_id, sp.variant_id, sp.price,
    sp.availability, sp.is_active, pr.name as product_name, pv.label as variant_label,
    s.owner_id as seller_id, s.status as shop_status, s.is_demo, s.root_shop_id,
    pr.status as product_status, seller_profile.account_type as seller_account_type
  into v_offer
  from public.shop_products sp
  join public.shops s on s.id = sp.shop_id
  join public.products pr on pr.id = sp.product_id
  left join public.product_variants pv on pv.id = sp.variant_id
  left join public.profiles seller_profile on seller_profile.id = s.owner_id
  where sp.id = p_offer_id
  for update of sp;

  if not found then raise exception 'العرض الذي اخترته لم يعد موجوداً.'; end if;
  if not v_offer.is_active or v_offer.availability = 'out_of_stock'
     or v_offer.shop_status <> 'active' or v_offer.is_demo
     or v_offer.product_status <> 'approved'
     or v_offer.seller_account_type <> 'merchant'
     or not private.shop_has_active_subscription(v_offer.root_shop_id) then
    raise exception 'هذا العرض غير متاح للطلب حالياً.';
  end if;
  if v_offer.seller_id = v_buyer_id then raise exception 'لا يمكنك إرسال طلب إلى متجرك الخاص.'; end if;

  insert into public.orders (buyer_id, seller_id, shop_id, customer_name, customer_phone, customer_note, total_usd)
  values (v_buyer_id, v_offer.seller_id, v_offer.shop_id, v_customer_name, v_customer_phone,
    nullif(btrim(p_customer_note), ''), round(v_offer.price * p_quantity, 2))
  returning id, public.orders.order_code into v_order_id, v_order_code;

  insert into public.order_items (order_id, offer_id, product_id, variant_id, product_name, variant_label, quantity, unit_price_usd, line_total_usd)
  values (v_order_id, v_offer.offer_id, v_offer.product_id, v_offer.variant_id, v_offer.product_name,
    v_offer.variant_label, p_quantity, v_offer.price, round(v_offer.price * p_quantity, 2));

  return query select v_order_id, v_order_code;
end;
$function$;

revoke all on function public.place_shop_order(uuid, integer, text, text, text) from public;
grant execute on function public.place_shop_order(uuid, integer, text, text, text) to authenticated;
