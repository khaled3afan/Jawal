-- Migration registry reconciliation note.
-- Supabase records version 20261215165423 with the name
-- switch_email_dispatch_to_named_secret_key, while the historical SQL
-- committed under this version implements protected owner/secondary-admin
-- roles. The original email-switch SQL is not recoverable from the registry.
-- The later 20261215222952 migration contains the verified named-secret
-- implementation. This file retains the applied admin SQL so a rebuild does
-- not lose the schema state, and the discrepancy is documented rather than
-- silently fabricated.

-- Add protected primary/secondary administrator roles.
alter table public.admins
  add column if not exists role text not null default 'admin';

-- The existing administrator remains the sole primary administrator.
update public.admins
set role = 'owner'
where user_id = (
  select user_id from public.admins order by created_at asc, user_id asc limit 1
)
and not exists (select 1 from public.admins where role = 'owner');

alter table public.admins drop constraint if exists admins_role_check;
alter table public.admins
  add constraint admins_role_check check (role in ('owner','admin'));

create unique index if not exists admins_single_owner_idx
  on public.admins ((role)) where role = 'owner';

create or replace function private.is_primary_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins
    where user_id = (select auth.uid()) and role = 'owner'
  );
$$;

create or replace function public.is_current_user_primary_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select private.is_primary_admin();
$$;

create or replace function public.admin_search_users(p_email text)
returns table(user_id uuid, email text, display_name text, account_type text)
language plpgsql stable security definer
set search_path = ''
as $$
declare v_term text := lower(btrim(coalesce(p_email,'')));
begin
  if auth.uid() is null or not private.is_primary_admin() then
    raise exception 'not authorized';
  end if;
  if length(v_term) < 3 then
    raise exception 'أدخل ثلاثة أحرف على الأقل للبحث';
  end if;
  return query
    select u.id, u.email::text, p.display_name, p.account_type
    from auth.users u
    left join public.profiles p on p.id = u.id
    where lower(coalesce(u.email,'')) like '%' || v_term || '%'
      and not exists (select 1 from public.admins a where a.user_id = u.id)
    order by case when lower(u.email) = v_term then 0 else 1 end, u.created_at desc
    limit 10;
end;
$$;

create or replace function public.admin_add_admin_by_email(p_email text)
returns uuid
language plpgsql security definer
set search_path = ''
as $$
declare v_user_id uuid;
begin
  if auth.uid() is null or not private.is_primary_admin() then
    raise exception 'not authorized';
  end if;
  if p_email is null or length(btrim(p_email)) < 3 then
    raise exception 'بريد إلكتروني غير صالح';
  end if;
  select u.id into v_user_id from auth.users u
  where lower(u.email) = lower(btrim(p_email)) limit 1;
  if v_user_id is null then
    raise exception 'لا يوجد حساب مسجل بهذا البريد الإلكتروني';
  end if;
  if exists (select 1 from public.admins where user_id = v_user_id) then
    raise exception 'هذا المستخدم مدير بالفعل';
  end if;
  insert into public.admins(user_id, role) values(v_user_id, 'admin');
  return v_user_id;
end;
$$;

create or replace function public.admin_remove_admin(p_user_id uuid)
returns boolean
language plpgsql security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_primary_admin() then
    raise exception 'not authorized';
  end if;
  if p_user_id is null or p_user_id = auth.uid() then
    raise exception 'لا يمكن إزالة حساب المدير الرئيسي';
  end if;
  delete from public.admins where user_id = p_user_id and role = 'admin';
  if not found then
    raise exception 'المدير غير موجود أو لا يمكن إزالته';
  end if;
  return true;
end;
$$;

create or replace function public.admin_list_admins()
returns table(user_id uuid, email text, display_name text, role text, created_at timestamptz)
language plpgsql stable security definer
set search_path = ''
as $$
begin
  if auth.uid() is null or not private.is_primary_admin() then
    raise exception 'not authorized';
  end if;
  return query
    select a.user_id, u.email::text, p.display_name, a.role, a.created_at
    from public.admins a
    join auth.users u on u.id = a.user_id
    left join public.profiles p on p.id = a.user_id
    order by case when a.role = 'owner' then 0 else 1 end, a.created_at;
end;
$$;

revoke all on function public.is_current_user_primary_admin() from public, anon;
revoke all on function public.admin_search_users(text) from public, anon;
revoke all on function public.admin_add_admin_by_email(text) from public, anon;
revoke all on function public.admin_remove_admin(uuid) from public, anon;
revoke all on function public.admin_list_admins() from public, anon;

grant execute on function public.is_current_user_primary_admin() to authenticated;
grant execute on function public.admin_search_users(text) to authenticated;
grant execute on function public.admin_add_admin_by_email(text) to authenticated;
grant execute on function public.admin_remove_admin(uuid) to authenticated;
grant execute on function public.admin_list_admins() to authenticated;
