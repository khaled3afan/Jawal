insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('shop-images','shop-images',true,3145728,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Public can view shop images" on storage.objects;
create policy "Public can view shop images"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'shop-images');

drop policy if exists "Shop owners can upload own shop images" on storage.objects;
create policy "Shop owners can upload own shop images"
on storage.objects for insert
to authenticated
with check (
  bucket_id = 'shop-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (
    select 1 from public.shops s
    where s.id::text = (storage.foldername(name))[2]
      and s.owner_id = (select auth.uid())
  )
);

drop policy if exists "Shop owners can update own shop images" on storage.objects;
create policy "Shop owners can update own shop images"
on storage.objects for update
to authenticated
using (
  bucket_id = 'shop-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (
    select 1 from public.shops s
    where s.id::text = (storage.foldername(name))[2]
      and s.owner_id = (select auth.uid())
  )
)
with check (
  bucket_id = 'shop-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (
    select 1 from public.shops s
    where s.id::text = (storage.foldername(name))[2]
      and s.owner_id = (select auth.uid())
  )
);

drop policy if exists "Shop owners can delete own shop images" on storage.objects;
create policy "Shop owners can delete own shop images"
on storage.objects for delete
to authenticated
using (
  bucket_id = 'shop-images'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and exists (
    select 1 from public.shops s
    where s.id::text = (storage.foldername(name))[2]
      and s.owner_id = (select auth.uid())
  )
);