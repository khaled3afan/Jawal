-- Use row-level security for general-notification creation instead of an exposed SECURITY DEFINER RPC.
revoke all on function public.admin_create_general_notification(text,text) from public, anon, authenticated;
drop function if exists public.admin_create_general_notification(text,text);

grant insert on public.admin_notifications to authenticated;
drop policy if exists "Admins create general notifications" on public.admin_notifications;
create policy "Admins create general notifications"
  on public.admin_notifications for insert to authenticated
  with check (
    private.is_admin()
    and category = 'general'
    and severity = 'info'
    and target_tab is null
    and entity_type is null
    and entity_id is null
    and created_by = (select auth.uid())
    and dedupe_key like 'general:%'
  );
