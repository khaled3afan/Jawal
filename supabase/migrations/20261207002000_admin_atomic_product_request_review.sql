
create or replace function public.admin_review_product_request(
  p_request_id uuid,
  p_action text,
  p_category_id integer default null,
  p_admin_note text default null
)
returns table(request_id uuid, product_id uuid, status public.request_status)
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_request public.product_requests%rowtype;
  v_category_id integer;
  v_brand_id integer;
  v_product_id uuid;
  v_status public.request_status;
  v_brand_name text;
begin
  if auth.uid() is null or not private.is_admin() then
    raise exception 'not authorized';
  end if;

  if p_action not in ('approve','reject') then
    raise exception 'action must be approve or reject';
  end if;

  if p_admin_note is not null and char_length(p_admin_note) > 1000 then
    raise exception 'admin note is too long';
  end if;

  select * into v_request
  from public.product_requests pr
  where pr.id = p_request_id
  for update;

  if not found then
    raise exception 'product request not found';
  end if;

  if v_request.status <> 'pending' then
    raise exception 'this request has already been reviewed';
  end if;

  if p_action = 'reject' then
    update public.product_requests pr
    set status = 'rejected',
        admin_note = coalesce(nullif(btrim(p_admin_note), ''), 'تم رفض الطلب من الإدارة'),
        reviewed_at = now()
    where pr.id = p_request_id;

    return query
    select p_request_id, null::uuid, 'rejected'::public.request_status;
    return;
  end if;

  v_category_id := coalesce(p_category_id, v_request.category_id);
  if v_category_id is null or not exists (
    select 1 from public.categories c where c.id = v_category_id
  ) then
    raise exception 'a valid product category is required';
  end if;

  v_brand_name := nullif(btrim(v_request.brand_name), '');
  if v_brand_name is not null then
    insert into public.brands(name, slug)
    values (
      v_brand_name,
      'brand-' || substr(replace(gen_random_uuid()::text, '-', ''), 1, 16)
    )
    on conflict (name) do update set name = excluded.name
    returning id into v_brand_id;
  end if;

  -- Serialize approvals for the same product identity to avoid duplicate catalog entries.
  perform pg_advisory_xact_lock(
    hashtextextended(
      lower(btrim(v_request.product_name)) || '|' ||
      v_category_id::text || '|' || coalesce(v_brand_id::text, ''),
      0
    )
  );

  select p.id into v_product_id
  from public.products p
  where lower(btrim(p.name)) = lower(btrim(v_request.product_name))
    and p.category_id = v_category_id
    and p.brand_id is not distinct from v_brand_id
    and p.status = 'approved'
  order by p.created_at asc
  limit 1
  for update;

  if v_product_id is null then
    insert into public.products(
      name, category_id, brand_id, description, status, created_by
    )
    values (
      btrim(v_request.product_name),
      v_category_id,
      v_brand_id,
      nullif(btrim(v_request.details), ''),
      'approved',
      auth.uid()
    )
    returning id into v_product_id;
  end if;

  update public.product_requests pr
  set status = 'approved',
      product_id = v_product_id,
      admin_note = nullif(btrim(p_admin_note), ''),
      reviewed_at = now()
  where pr.id = p_request_id;

  return query
  select p_request_id, v_product_id, 'approved'::public.request_status;
end;
$function$;

revoke all on function public.admin_review_product_request(uuid,text,integer,text) from public, anon, authenticated;
grant execute on function public.admin_review_product_request(uuid,text,integer,text) to authenticated;

comment on function public.admin_review_product_request(uuid,text,integer,text)
is 'Atomically reviews a product request and creates or reuses the matching approved catalog product. Requires admin RLS policies.';
