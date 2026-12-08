-- Product catalog requests are a merchant workflow, not a customer feature.
drop policy if exists "requests insert" on public.product_requests;

create policy "requests insert"
on public.product_requests
for insert
to authenticated
with check (
  requested_by = (select auth.uid())
  and status = 'pending'::public.request_status
  and product_id is null
  and admin_note is null
  and exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.account_type = 'merchant'
  )
);
