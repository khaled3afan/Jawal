create index subscription_payment_requests_root_shop_idx
  on public.subscription_payment_requests(root_shop_id);
create index subscription_payment_requests_reviewed_by_idx
  on public.subscription_payment_requests(reviewed_by);
create index subscription_payment_requests_subscription_idx
  on public.subscription_payment_requests(subscription_id);
create index subscription_payment_settings_updated_by_idx
  on public.subscription_payment_settings(updated_by);
create unique index subscription_payment_requests_one_pending_per_root_uidx
  on public.subscription_payment_requests(root_shop_id)
  where status in ('pending_review','pending_contact');