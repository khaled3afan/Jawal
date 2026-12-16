-- Restrict subscription payment settings updates to the primary owner.
-- Reconstructed from the live Supabase policy definition because the original
-- SQL text is not retained in supabase_migrations.schema_migrations.

alter table public.subscription_payment_settings enable row level security;

drop policy if exists subscription_payment_settings_admin_update
  on public.subscription_payment_settings;
drop policy if exists subscription_payment_settings_owner_update
  on public.subscription_payment_settings;

create policy subscription_payment_settings_owner_update
  on public.subscription_payment_settings
  as permissive
  for update
  to authenticated
  using (private.is_primary_admin())
  with check (private.is_primary_admin());
