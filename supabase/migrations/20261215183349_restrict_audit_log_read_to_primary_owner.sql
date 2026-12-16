-- Restrict administrative audit-log reads to the primary owner.
-- Reconstructed from the live Supabase policy definition because the original
-- SQL text is not retained in supabase_migrations.schema_migrations.

alter table public.admin_audit_logs enable row level security;

drop policy if exists "Admins can read audit logs"
  on public.admin_audit_logs;
drop policy if exists "Primary owner can read audit logs"
  on public.admin_audit_logs;

create policy "Primary owner can read audit logs"
  on public.admin_audit_logs
  as permissive
  for select
  to authenticated
  using (private.is_primary_admin());

revoke all on public.admin_audit_logs from public, anon, authenticated;
grant select on public.admin_audit_logs to authenticated;
