-- User-facing notification inbox with per-account read state and admin broadcasts.
create table if not exists public.user_notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  audience text not null check (audience in ('merchant','customer')),
  title text not null check (char_length(btrim(title)) between 3 and 160),
  body text not null check (char_length(btrim(body)) between 3 and 1000),
  target_path text check (
    target_path is null or (
      char_length(target_path) <= 500
      and left(target_path,1) = '/'
      and left(target_path,2) <> '//'
    )
  ),
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists user_notifications_recipient_created_idx
  on public.user_notifications(recipient_id, created_at desc);
create index if not exists user_notifications_unread_idx
  on public.user_notifications(recipient_id, created_at desc)
  where read_at is null;

alter table public.user_notifications enable row level security;
revoke all on public.user_notifications from anon, authenticated;
grant select on public.user_notifications to authenticated;
grant update (read_at) on public.user_notifications to authenticated;

drop policy if exists "Users read their own notifications" on public.user_notifications;
create policy "Users read their own notifications"
  on public.user_notifications for select to authenticated
  using (recipient_id = (select auth.uid()));

drop policy if exists "Users mark their own notifications read" on public.user_notifications;
create policy "Users mark their own notifications read"
  on public.user_notifications for update to authenticated
  using (recipient_id = (select auth.uid()))
  with check (recipient_id = (select auth.uid()));

create or replace function public.admin_send_user_notification(
  p_audience text,
  p_title text,
  p_body text,
  p_target_path text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_count integer := 0;
begin
  if (select auth.uid()) is null or not private.is_admin() then
    raise exception 'Not authorized';
  end if;
  if p_audience not in ('merchant','customer') then
    raise exception 'نوع المستلمين غير صالح';
  end if;
  if p_title is null or char_length(btrim(p_title)) not between 3 and 160 then
    raise exception 'عنوان الإشعار يجب أن يكون بين 3 و160 حرفاً';
  end if;
  if p_body is null or char_length(btrim(p_body)) not between 3 and 1000 then
    raise exception 'نص الإشعار يجب أن يكون بين 3 و1000 حرف';
  end if;
  if p_target_path is not null and (
    char_length(p_target_path) > 500
    or left(p_target_path,1) <> '/'
    or left(p_target_path,2) = '//'
  ) then
    raise exception 'رابط الإشعار يجب أن يكون مساراً داخلياً صالحاً';
  end if;

  insert into public.user_notifications(recipient_id,audience,title,body,target_path,created_by)
  select p.id, p.account_type, btrim(p_title), btrim(p_body), nullif(btrim(p_target_path),''), (select auth.uid())
  from public.profiles p
  where p.account_type = p_audience
    and not exists (select 1 from public.admins a where a.user_id = p.id);

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

revoke all on function public.admin_send_user_notification(text,text,text,text) from public, anon, authenticated;
grant execute on function public.admin_send_user_notification(text,text,text,text) to authenticated;

do $publication$
begin
  if exists(select 1 from pg_publication where pubname='supabase_realtime')
     and not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='user_notifications') then
    alter publication supabase_realtime add table public.user_notifications;
  end if;
end;
$publication$;
