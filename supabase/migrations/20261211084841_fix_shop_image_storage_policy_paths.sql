-- Fix ambiguous "name" references in shop image storage policies.
-- Qualify storage.objects.name so folder validation checks the uploaded object path.
drop policy if exists "Shop owners can upload own shop images" on storage.objects;
create policy "Shop owners can upload own shop images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'shop-images'
  and (storage.foldername(storage.objects.name))[1] = (select auth.uid())::text
  and exists (select 1 from public.shops s
    where s.id::text = (storage.foldername(storage.objects.name))[2]
      and s.owner_id = (select auth.uid()))
);
drop policy if exists "Shop owners can update own shop images" on storage.objects;
create policy "Shop owners can update own shop images"
on storage.objects for update to authenticated
using (
  bucket_id = 'shop-images'
  and (storage.foldername(storage.objects.name))[1] = (select auth.uid())::text
  and exists (select 1 from public.shops s
    where s.id::text = (storage.foldername(storage.objects.name))[2]
      and s.owner_id = (select auth.uid()))
)
with check (
  bucket_id = 'shop-images'
  and (storage.foldername(storage.objects.name))[1] = (select auth.uid())::text
  and exists (select 1 from public.shops s
    where s.id::text = (storage.foldername(storage.objects.name))[2]
      and s.owner_id = (select auth.uid()))
);
drop policy if exists "Shop owners can delete own shop images" on storage.objects;
create policy "Shop owners can delete own shop images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'shop-images'
  and (storage.foldername(storage.objects.name))[1] = (select auth.uid())::text
  and exists (select 1 from public.shops s
    where s.id::text = (storage.foldername(storage.objects.name))[2]
      and s.owner_id = (select auth.uid()))
);