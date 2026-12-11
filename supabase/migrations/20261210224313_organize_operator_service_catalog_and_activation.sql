-- Organize operator services into a public category catalog and support direct activation.
alter table public.operator_services
  add column if not exists service_category text not null default 'other',
  add column if not exists duration_tag text not null default 'unspecified',
  add column if not exists activation_method text not null default 'dial',
  add column if not exists activation_target text,
  add column if not exists activation_message text;

alter table public.operator_services
  drop constraint if exists operator_services_service_category_check;
alter table public.operator_services
  add constraint operator_services_service_category_check
  check (service_category in ('internet','messages','minutes','bundles','other'));

alter table public.operator_services
  drop constraint if exists operator_services_duration_tag_check;
alter table public.operator_services
  add constraint operator_services_duration_tag_check
  check (duration_tag in ('daily','weekly','monthly','other','unspecified'));

alter table public.operator_services
  drop constraint if exists operator_services_activation_method_check;
alter table public.operator_services
  add constraint operator_services_activation_method_check
  check (activation_method in ('dial','sms','app','link','none'));

update public.operator_services
set service_category='internet', duration_tag='daily'
where title='باقة السوشال ميديا اليومية – 4 غيغابايت';

update public.operator_services
set service_category='bundles', duration_tag='weekly'
where title='الباقة الأسبوعية – 6 غيغابايت';

update public.operator_services
set service_category='bundles', duration_tag='monthly'
where title='الباقة الشهرية الشاملة – 10 غيغابايت';

update public.operator_services
set service_category='bundles', duration_tag='unspecified'
where title in ('قائمة باقات ميكس / سيرف','باقات الساعات وBOOM');

update public.operator_services
set service_category='other', duration_tag='unspecified'
where title='باقات عالندهة';

create index if not exists operator_services_public_catalog_idx
  on public.operator_services (operator_id, service_category, duration_tag, title)
  where is_published=true and is_demo=false;
