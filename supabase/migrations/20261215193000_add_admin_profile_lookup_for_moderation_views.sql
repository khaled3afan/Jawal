create or replace function public.admin_get_profiles_for_users(p_user_ids uuid[])
returns table(id uuid, display_name text, phone text)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;
  if coalesce(cardinality(p_user_ids),0) > 1000 then
    raise exception 'too many profile ids';
  end if;
  return query
    select p.id,p.display_name,p.phone
    from public.profiles p
    where p.id = any(coalesce(p_user_ids,'{}'::uuid[]));
end;
$$;
revoke all on function public.admin_get_profiles_for_users(uuid[]) from public, anon;
grant execute on function public.admin_get_profiles_for_users(uuid[]) to authenticated;