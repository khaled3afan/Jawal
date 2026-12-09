alter table public.homepage_product_highlights
  add column if not exists starts_at timestamptz,
  add column if not exists ends_at timestamptz;

alter table public.homepage_product_highlights
  drop constraint if exists homepage_product_highlights_valid_schedule;

alter table public.homepage_product_highlights
  add constraint homepage_product_highlights_valid_schedule
  check (starts_at is null or ends_at is null or ends_at > starts_at);

create index if not exists homepage_product_highlights_active_schedule_idx
on public.homepage_product_highlights (starts_at, ends_at)
where is_active = true;
