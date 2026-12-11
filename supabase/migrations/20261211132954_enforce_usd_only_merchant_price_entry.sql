alter table public.shop_products
  drop constraint if exists shop_products_entered_currency_check,
  drop constraint if exists shop_products_syp_conversion_check;

alter table public.shop_products
  add constraint shop_products_entered_currency_usd_only_check
  check (entered_currency is null or entered_currency = 'USD');

create or replace function public.touch_shop_product()
returns trigger
language plpgsql
set search_path = ''
as $function$
begin
  if new.entered_currency = 'SYP' then
    raise exception 'Merchant prices must be entered in USD only';
  elsif new.entered_currency = 'USD' then
    if new.entered_price is null or new.entered_price <= 0 then
      raise exception 'entered_price must be greater than zero';
    end if;

    new.price := new.entered_price;
    new.currency := 'USD';
    new.exchange_rate := null;
    new.exchange_rate_source := null;
    new.exchange_rate_at := null;
  elsif new.entered_currency is null then
    if new.currency <> 'USD' or new.price is null or new.price <= 0 then
      raise exception 'Shop product prices must be positive USD values';
    end if;
    new.exchange_rate := null;
    new.exchange_rate_source := null;
    new.exchange_rate_at := null;
  else
    raise exception 'Unsupported entered currency';
  end if;

  new.updated_at := now();

  if tg_op = 'INSERT' then
    new.price_updated_at := now();
  elsif new.price is distinct from old.price
     or new.entered_price is distinct from old.entered_price
     or new.entered_currency is distinct from old.entered_currency then
    new.price_updated_at := now();
  end if;

  return new;
end;
$function$;
