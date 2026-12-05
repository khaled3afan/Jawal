-- Store location details used by merchant branch registration.
-- The existing geography(Point,4326) location column and GiST index are reused.
alter table public.shops
  add column if not exists city text,
  add column if not exists area text;
