create or replace function public.admin_set_usd_syp_rate(
  p_rate numeric,
  p_source text,
  p_captured_at timestamptz
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
begin
  if not private.is_admin() then
    raise exception 'not authorized';
  end if;

  if p_rate is null or p_rate <= 0 then
    raise exception 'exchange rate must be greater than zero';
  end if;
  if p_source is null or length(btrim(p_source)) = 0 then
    raise exception 'exchange rate source is required';
  end if;
  if p_captured_at is null then
    raise exception 'exchange rate timestamp is required';
  end if;

  update public.exchange_rates
     set is_active = false
   where base_currency = 'USD'
     and quote_currency = 'SYP'
     and is_active = true
     and is_demo = false;

  insert into public.exchange_rates
    (base_currency, quote_currency, rate, source, captured_at, is_active, is_demo)
  values
    ('USD', 'SYP', p_rate, btrim(p_source), p_captured_at, true, false)
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function public.admin_set_usd_syp_rate(numeric,text,timestamptz) from public;
revoke all on function public.admin_set_usd_syp_rate(numeric,text,timestamptz) from anon;
grant execute on function public.admin_set_usd_syp_rate(numeric,text,timestamptz) to authenticated;

comment on function public.admin_set_usd_syp_rate(numeric,text,timestamptz) is
'Atomically replaces the active non-demo USD/SYP exchange rate for authenticated administrators.';
