create index if not exists admin_order_notes_created_by_idx
  on public.admin_order_notes(created_by);
create index if not exists product_shop_review_reports_reporter_id_idx
  on public.product_shop_review_reports(reporter_id);
create index if not exists product_shop_review_reports_reviewed_by_idx
  on public.product_shop_review_reports(reviewed_by);
create index if not exists product_shop_reviews_moderated_by_idx
  on public.product_shop_reviews(moderated_by);
create index if not exists product_shop_reviews_reviewer_id_idx
  on public.product_shop_reviews(reviewer_id);
create index if not exists order_status_history_order_id_created_at_idx
  on public.order_status_history(order_id,created_at);
create index if not exists order_status_history_changed_by_idx
  on public.order_status_history(changed_by);
create index if not exists merchant_applications_governorate_id_idx
  on public.merchant_applications(governorate_id);
create index if not exists merchant_applications_reviewed_by_idx
  on public.merchant_applications(reviewed_by);
