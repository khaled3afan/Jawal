drop policy if exists subscription_payment_requests_read on public.subscription_payment_requests;
create policy subscription_payment_requests_read on public.subscription_payment_requests for select to authenticated using(owner_id=(select auth.uid()) or private.is_primary_admin());
drop policy if exists subscription_payment_requests_admin_update on public.subscription_payment_requests;
create policy subscription_payment_requests_owner_update on public.subscription_payment_requests for update to authenticated using(private.is_primary_admin()) with check(private.is_primary_admin());
