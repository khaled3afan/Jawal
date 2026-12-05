-- Lock profile account_type after registration and make SYP conversion use the
-- currently active, non-demo USD/SYP rate maintained by administrators.

-- The profile row owner may edit ordinary profile fields, but not account_type.
create or replace function public.prevent_profile_account_type_change()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.account_type is distinct from old.account_type then
    raise exception 'account_type is immutable after registration';
  end if;
  return new;
end;
$$;

drop trigger if exists profiles_account_type_immutable on public.profiles;
create trigger profiles_account_type_immutable
before update of account_type on public.profiles
for each row
execute function public.prevent_profile_account_type_change();

-- Remove broad table grants and re-grant only the profile operations the
-- authenticated client needs. Profile creation remains handled by Auth trigger.
revoke all on table public.profiles from anon;
revoke insert, delete, truncate, references, trigger on table public.profiles from authenticated;
revoke update on table public.profiles from authenticated;
grant select on table public.profiles to authenticated;
grant update (display_name, phone, preferred_currency, governorate_id)
  on table public.profiles to authenticated;

-- The admins table is internal authorization data. Access it only through
-- SECURITY DEFINER authorization helpers and trusted database operations.
revoke all on table public.admins from anon, authenticated;

-- Public users may read active, non-demo exchange rates, but only authenticated
-- admins may create, activate, change, or delete rates (enforced by existing RLS).
revoke all on table public.exchange_rates from anon;
grant select on table public.exchange_rates to anon;

-- Only one active, non-demo rate may exist for a currency pair.
create unique index if not exists exchange_rates_one_active_real_pair
  on public.exchange_rates (base_currency, quote_currency)
  where is_active = true and is_demo = false;

-- Replace client-supplied conversion metadata with the active rate stored by an
-- administrator. Existing SYP offers retain their original conversion snapshot
-- when unrelated fields (availability/note) are updated.
create or replace function public.touch_shop_product()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_rate numeric;
  v_source text;
  v_captured_at timestamptz;
begin
  if new.entered_currency = 'SYP' then
    if new.entered_price is null or new.entered_price <= 0 then
      raise exception 'entered_price must be greater than zero';
    end if;

    if tg_op = 'UPDATE'
       and new.entered_price is not distinct from old.entered_price
       and new.entered_currency is not distinct from old.entered_currency then
      -- Preserve the original server-generated conversion snapshot.
      new.price := old.price;
      new.currency := old.currency;
      new.exchange_rate := old.exchange_rate;
      new.exchange_rate_source := old.exchange_rate_source;
      new.exchange_rate_at := old.exchange_rate_at;
    else
      select er.rate, er.source, er.captured_at
        into v_rate, v_source, v_captured_at
      from public.exchange_rates er
      where er.base_currency = 'USD'
        and er.quote_currency = 'SYP'
        and er.is_active = true
        and er.is_demo = false
      order by er.captured_at desc
      limit 1;

      if v_rate is null or v_rate <= 0 or v_source is null or v_captured_at is null then
        raise exception 'No active administrator-managed USD/SYP exchange rate is available';
      end if;

      new.price := round(new.entered_price / v_rate, 2);
      new.currency := 'USD';
      new.exchange_rate := v_rate;
      new.exchange_rate_source := v_source;
      new.exchange_rate_at := v_captured_at;
    end if;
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
$$;
