-- Keep the established root category and remove only the unused duplicate.
-- Category 13 had no products, requests, or child categories at migration time.
delete from public.categories where id = 13 and parent_id is null and lower(btrim(name_ar)) = 'هواتف'
  and not exists (select 1 from public.products where category_id = 13)
  and not exists (select 1 from public.product_requests where category_id = 13)
  and not exists (select 1 from public.categories where parent_id = 13);

-- Category names must be unique within the same parent (including root categories).
create unique index if not exists categories_unique_name_per_parent
  on public.categories (coalesce(parent_id, -1), lower(btrim(name_ar)));

-- Prevent a category from becoming its own parent or one of its descendants.
create or replace function public.prevent_category_parent_cycle()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.parent_id is null then
    return new;
  end if;
  if new.parent_id = new.id then
    raise exception 'لا يمكن جعل القسم أبًا لنفسه.' using errcode = '23514';
  end if;
  if tg_op = 'UPDATE' then
    if exists (
      with recursive descendants(id) as (
        select id from public.categories where parent_id = new.id
        union all
        select c.id from public.categories c join descendants d on c.parent_id = d.id
      )
      select 1 from descendants where id = new.parent_id
    ) then
      raise exception 'لا يمكن نقل القسم إلى أحد أقسامه الفرعية.' using errcode = '23514';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists categories_prevent_parent_cycle on public.categories;
create trigger categories_prevent_parent_cycle
before insert or update of parent_id on public.categories
for each row execute function public.prevent_category_parent_cycle();
