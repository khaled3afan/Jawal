drop policy if exists "Users read own merchant applications" on public.merchant_applications;
drop policy if exists "Admins read merchant applications" on public.merchant_applications;
drop policy if exists "Applicants and admins read merchant applications" on public.merchant_applications;
create policy "Applicants and admins read merchant applications"
  on public.merchant_applications for select to authenticated
  using (user_id = (select auth.uid()) or private.is_admin());
