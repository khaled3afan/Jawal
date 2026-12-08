create or replace function public.admin_list_merchants()
returns table (
  user_id uuid,
  display_name text,
  phone text,
  created_at timestamptz,
  shops_count bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_admin() then
    raise exception 'not authorized';
  end if;

  return query
  select p.id, p.display_name, p.phone, p.created_at,
         count(s.id)::bigint as shops_count
  from public.profiles p
  left join public.shops s on s.owner_id = p.id
  where p.account_type = 'merchant'
  group by p.id, p.display_name, p.phone, p.created_at
  order by p.created_at desc;
end;
$$;

revoke all on function public.admin_list_merchants() from public;
revoke all on function public.admin_list_merchants() from anon;
grant execute on function public.admin_list_merchants() to authenticated;

comment on function public.admin_list_merchants() is
'Returns limited merchant directory data only to authenticated administrators.';
