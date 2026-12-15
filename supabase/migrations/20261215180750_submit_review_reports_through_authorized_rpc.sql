revoke insert on table public.product_shop_review_reports from public, anon, authenticated;
drop policy if exists "Users can submit review reports" on public.product_shop_review_reports;

create or replace function public.submit_review_report(
  p_review_id uuid,
  p_reason text,
  p_details text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reviewer_id uuid;
  v_report_id uuid;
begin
  if auth.uid() is null then raise exception 'يجب تسجيل الدخول أولاً.'; end if;
  if p_reason not in ('spam','abuse','false_information','conflict_of_interest','other') then
    raise exception 'سبب البلاغ غير صالح.';
  end if;
  if p_details is not null and char_length(p_details)>1000 then
    raise exception 'تفاصيل البلاغ أطول من الحد المسموح.';
  end if;

  select reviewer_id into v_reviewer_id
  from public.product_shop_reviews
  where id=p_review_id and moderation_status='published';
  if not found then raise exception 'التقييم غير موجود أو لم يعد منشوراً.'; end if;
  if v_reviewer_id=auth.uid() then raise exception 'لا يمكنك الإبلاغ عن تقييمك الخاص.'; end if;

  insert into public.product_shop_review_reports(review_id,reporter_id,reason,details)
  values(p_review_id,auth.uid(),p_reason,nullif(btrim(p_details),''))
  returning id into v_report_id;
  return v_report_id;
end;
$$;
revoke all on function public.submit_review_report(uuid,text,text) from public, anon;
grant execute on function public.submit_review_report(uuid,text,text) to authenticated;
