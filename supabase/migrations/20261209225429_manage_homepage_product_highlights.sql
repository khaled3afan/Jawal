create table if not exists public.homepage_product_highlights (
  product_id uuid primary key references public.products(id) on delete cascade,
  is_featured boolean not null default false,
  is_offer boolean not null default false,
  is_active boolean not null default true,
  featured_order integer not null default 100,
  offer_order integer not null default 100,
  offer_badge text not null default 'عرض من المتاجر',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint homepage_product_highlights_offer_badge_length check (char_length(offer_badge) <= 40),
  constraint homepage_product_highlights_nonnegative_orders check (featured_order >= 0 and offer_order >= 0)
);

alter table public.homepage_product_highlights enable row level security;

grant select on public.homepage_product_highlights to anon, authenticated;
grant insert, update, delete on public.homepage_product_highlights to authenticated;

drop policy if exists "Public can read active homepage highlights" on public.homepage_product_highlights;
create policy "Public can read active homepage highlights"
on public.homepage_product_highlights for select
to anon, authenticated
using (is_active = true);

drop policy if exists "Admins can read all homepage highlights" on public.homepage_product_highlights;
create policy "Admins can read all homepage highlights"
on public.homepage_product_highlights for select
to authenticated
using ((select private.is_admin()));

drop policy if exists "Admins can insert homepage highlights" on public.homepage_product_highlights;
create policy "Admins can insert homepage highlights"
on public.homepage_product_highlights for insert
to authenticated
with check ((select private.is_admin()));

drop policy if exists "Admins can update homepage highlights" on public.homepage_product_highlights;
create policy "Admins can update homepage highlights"
on public.homepage_product_highlights for update
to authenticated
using ((select private.is_admin()))
with check ((select private.is_admin()));

drop policy if exists "Admins can delete homepage highlights" on public.homepage_product_highlights;
create policy "Admins can delete homepage highlights"
on public.homepage_product_highlights for delete
to authenticated
using ((select private.is_admin()));

create index if not exists homepage_product_highlights_active_featured_idx
on public.homepage_product_highlights (featured_order, product_id)
where is_active = true and is_featured = true;

create index if not exists homepage_product_highlights_active_offers_idx
on public.homepage_product_highlights (offer_order, product_id)
where is_active = true and is_offer = true;
