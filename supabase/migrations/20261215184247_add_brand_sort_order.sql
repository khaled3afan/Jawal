alter table public.brands
  add column if not exists sort_order integer not null default 0;

with ranked as (
  select id, row_number() over (order by name asc, id asc) - 1 as position
  from public.brands
)
update public.brands b
set sort_order = ranked.position
from ranked
where b.id = ranked.id;
