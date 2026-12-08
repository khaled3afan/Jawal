-- Reconcile the already-present city and area columns with migration history.
alter table public.shops
  add column if not exists city text,
  add column if not exists area text;

comment on column public.shops.city is
  'City or locality used for shop discovery and address display.';
comment on column public.shops.area is
  'Neighborhood or subdistrict used for shop discovery and address display.';