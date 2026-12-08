-- Jawal Syria consolidated baseline candidate.
-- Generated from the live Supabase schema on 2026-12-08.
-- Idempotent: intended to be run once on a clean database or against the matching live schema.
-- Does not seed demo/user/product data. Supabase-managed schemas are not recreated.
create schema if not exists extensions;
create schema if not exists private;
create extension if not exists postgis with schema extensions;
create extension if not exists pg_trgm with schema extensions;
set search_path = public, extensions;

create schema if not exists extensions;
create schema if not exists private;
create extension if not exists postgis with schema extensions;
create extension if not exists pg_trgm with schema extensions;
set search_path = public, extensions;
-- Enums

do $jawal_type$ begin
 if not exists (select 1 from pg_type t join pg_namespace n on n.oid=t.typnamespace where n.nspname='public' and t.typname='availability_status') then
  create type public.availability_status as enum ('in_stock', 'low_stock', 'out_of_stock');
 end if;
end $jawal_type$;

do $jawal_type$ begin
 if not exists (select 1 from pg_type t join pg_namespace n on n.oid=t.typnamespace where n.nspname='public' and t.typname='item_condition') then
  create type public.item_condition as enum ('new', 'used', 'refurbished');
 end if;
end $jawal_type$;

do $jawal_type$ begin
 if not exists (select 1 from pg_type t join pg_namespace n on n.oid=t.typnamespace where n.nspname='public' and t.typname='product_status') then
  create type public.product_status as enum ('pending', 'approved', 'rejected');
 end if;
end $jawal_type$;

do $jawal_type$ begin
 if not exists (select 1 from pg_type t join pg_namespace n on n.oid=t.typnamespace where n.nspname='public' and t.typname='request_status') then
  create type public.request_status as enum ('pending', 'approved', 'rejected');
 end if;
end $jawal_type$;

do $jawal_type$ begin
 if not exists (select 1 from pg_type t join pg_namespace n on n.oid=t.typnamespace where n.nspname='public' and t.typname='shop_status') then
  create type public.shop_status as enum ('active', 'suspended');
 end if;
end $jawal_type$;

-- Tables (foreign keys deferred until every table exists)
create table if not exists public.accessory_compatibility (accessory_id uuid not null,
phone_id uuid not null,
constraint accessory_compatibility_pkey PRIMARY KEY (accessory_id, phone_id));

create table if not exists public.admins (user_id uuid not null,
created_at timestamp with time zone default now() not null,
constraint admins_pkey PRIMARY KEY (user_id));

create table if not exists public.brands (id integer generated always as identity not null,
name text not null,
slug text not null,
logo_url text,
constraint brands_name_key UNIQUE (name),
constraint brands_pkey PRIMARY KEY (id),
constraint brands_slug_key UNIQUE (slug));

create table if not exists public.categories (id integer generated always as identity not null,
parent_id integer,
name_ar text not null,
slug text not null,
sort_order integer default 0 not null,
constraint categories_pkey PRIMARY KEY (id),
constraint categories_slug_key UNIQUE (slug));

create table if not exists public.exchange_rates (id uuid default gen_random_uuid() not null,
base_currency text not null,
quote_currency text not null,
rate numeric(18,6) not null,
source text not null,
captured_at timestamp with time zone not null,
is_active boolean default false not null,
is_demo boolean default false not null,
created_at timestamp with time zone default now() not null,
constraint exchange_rates_base_currency_check CHECK ((base_currency = ANY (ARRAY['USD'::text, 'SYP'::text]))),
constraint exchange_rates_check CHECK ((base_currency <> quote_currency)),
constraint exchange_rates_pkey PRIMARY KEY (id),
constraint exchange_rates_quote_currency_check CHECK ((quote_currency = ANY (ARRAY['USD'::text, 'SYP'::text]))),
constraint exchange_rates_rate_check CHECK ((rate > (0)::numeric)));

create table if not exists public.governorates (id smallint generated always as identity not null,
name_ar text not null,
name_en text,
constraint governorates_name_ar_key UNIQUE (name_ar),
constraint governorates_pkey PRIMARY KEY (id));

create table if not exists public.merchant_trial_claims (owner_id uuid not null,
root_shop_id uuid not null,
claimed_at timestamp with time zone default now() not null,
trial_starts_at timestamp with time zone not null,
trial_ends_at timestamp with time zone not null,
constraint merchant_trial_claims_pkey PRIMARY KEY (owner_id),
constraint merchant_trial_claims_root_shop_id_key UNIQUE (root_shop_id),
constraint merchant_trial_claims_valid_period CHECK ((trial_ends_at > trial_starts_at)));

create table if not exists public.mobile_operators (id uuid default gen_random_uuid() not null,
name text not null,
slug text not null,
logo_url text,
is_active boolean default true not null,
is_demo boolean default false not null,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint mobile_operators_pkey PRIMARY KEY (id),
constraint mobile_operators_slug_key UNIQUE (slug));

create table if not exists public.operator_services (id uuid default gen_random_uuid() not null,
operator_id uuid not null,
title text not null,
service_type text not null,
description text,
activation_code text,
price_amount numeric(14,2),
price_currency text,
validity text,
source_url text,
verified_at timestamp with time zone,
is_published boolean default false not null,
is_demo boolean default false not null,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint operator_services_check CHECK (((price_amount IS NULL) = (price_currency IS NULL))),
constraint operator_services_pkey PRIMARY KEY (id),
constraint operator_services_price_amount_check CHECK (((price_amount IS NULL) OR (price_amount >= (0)::numeric))),
constraint operator_services_price_currency_check CHECK ((price_currency = ANY (ARRAY['SYP'::text, 'USD'::text]))),
constraint operator_services_service_type_check CHECK ((service_type = ANY (ARRAY['package'::text, 'offer'::text, 'activation_code'::text, 'instruction'::text]))));

create table if not exists public.order_items (id uuid default gen_random_uuid() not null,
order_id uuid not null,
offer_id uuid,
product_id uuid,
variant_id uuid,
product_name text not null,
variant_label text,
quantity integer not null,
unit_price_usd numeric(12,2) not null,
line_total_usd numeric(12,2) not null,
created_at timestamp with time zone default now() not null,
constraint order_items_line_total_usd_check CHECK ((line_total_usd > (0)::numeric)),
constraint order_items_pkey PRIMARY KEY (id),
constraint order_items_quantity_check CHECK (((quantity >= 1) AND (quantity <= 20))),
constraint order_items_unit_price_usd_check CHECK ((unit_price_usd > (0)::numeric)));

create table if not exists public.orders (id uuid default gen_random_uuid() not null,
order_code text default ('JWS-'::text || upper(substr(replace((gen_random_uuid())::text, '-'::text, ''::text), 1, 8))) not null,
buyer_id uuid not null,
seller_id uuid not null,
shop_id uuid not null,
status text default 'pending'::text not null,
customer_name text not null,
customer_phone text not null,
customer_note text,
merchant_note text,
total_usd numeric(12,2) not null,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
status_updated_at timestamp with time zone default now() not null,
constraint orders_customer_name_length CHECK (((char_length(customer_name) >= 2) AND (char_length(customer_name) <= 120))),
constraint orders_customer_note_length CHECK (((customer_note IS NULL) OR (char_length(customer_note) <= 1000))),
constraint orders_customer_phone_length CHECK (((char_length(customer_phone) >= 5) AND (char_length(customer_phone) <= 30))),
constraint orders_distinct_buyer_seller CHECK ((buyer_id <> seller_id)),
constraint orders_merchant_note_length CHECK (((merchant_note IS NULL) OR (char_length(merchant_note) <= 1000))),
constraint orders_order_code_key UNIQUE (order_code),
constraint orders_pkey PRIMARY KEY (id),
constraint orders_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'accepted'::text, 'preparing'::text, 'ready'::text, 'completed'::text, 'rejected'::text, 'cancelled'::text]))),
constraint orders_total_usd_check CHECK ((total_usd > (0)::numeric)));

create table if not exists public.product_requests (id uuid default gen_random_uuid() not null,
requested_by uuid not null,
shop_id uuid,
category_id integer,
brand_name text,
product_name text not null,
details text,
image_url text,
status request_status default 'pending'::request_status not null,
admin_note text,
product_id uuid,
created_at timestamp with time zone default now() not null,
reviewed_at timestamp with time zone,
constraint product_requests_pkey PRIMARY KEY (id));

create table if not exists public.product_variants (id uuid default gen_random_uuid() not null,
product_id uuid not null,
label text not null,
storage_gb integer,
ram_gb integer,
color text,
constraint product_variants_id_product_id_key UNIQUE (id, product_id),
constraint product_variants_pkey PRIMARY KEY (id),
constraint product_variants_product_id_label_key UNIQUE (product_id, label));

create table if not exists public.products (id uuid default gen_random_uuid() not null,
category_id integer not null,
brand_id integer,
name text not null,
model text,
description text,
specs jsonb default '{}'::jsonb not null,
image_url text,
release_year smallint,
status product_status default 'approved'::product_status not null,
created_by uuid,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint products_pkey PRIMARY KEY (id));

create table if not exists public.profiles (id uuid not null,
display_name text,
phone text,
created_at timestamp with time zone default now() not null,
account_type text default 'customer'::text not null,
preferred_currency text default 'USD'::text not null,
governorate_id smallint,
preferred_latitude numeric(9,6),
preferred_longitude numeric(9,6),
preferred_location_label text,
preferred_area_id text,
preferred_location_source text,
constraint profiles_account_type_check CHECK ((account_type = ANY (ARRAY['customer'::text, 'merchant'::text]))),
constraint profiles_pkey PRIMARY KEY (id),
constraint profiles_preferred_coordinates_check CHECK ((((preferred_latitude IS NULL) AND (preferred_longitude IS NULL)) OR (((preferred_latitude >= ('-90'::integer)::numeric) AND (preferred_latitude <= (90)::numeric)) AND ((preferred_longitude >= ('-180'::integer)::numeric) AND (preferred_longitude <= (180)::numeric))))),
constraint profiles_preferred_currency_check CHECK ((preferred_currency = ANY (ARRAY['USD'::text, 'SYP'::text]))),
constraint profiles_preferred_location_source_check CHECK (((preferred_location_source IS NULL) OR (preferred_location_source = ANY (ARRAY['gps'::text, 'manual'::text])))));

create table if not exists public.shop_branch_requests (id uuid default gen_random_uuid() not null,
root_shop_id uuid not null,
owner_id uuid not null,
governorate_id smallint not null,
city text not null,
area text,
address text not null,
description text,
location geography(Point,4326) not null,
phone text,
whatsapp text,
status text default 'pending'::text not null,
admin_note text,
reviewed_by uuid,
reviewed_at timestamp with time zone,
created_shop_id uuid,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint shop_branch_requests_address_check CHECK (((char_length(btrim(address)) >= 1) AND (char_length(btrim(address)) <= 300))),
constraint shop_branch_requests_city_check CHECK (((char_length(btrim(city)) >= 1) AND (char_length(btrim(city)) <= 120))),
constraint shop_branch_requests_pkey PRIMARY KEY (id),
constraint shop_branch_requests_review_consistency CHECK ((((status = 'pending'::text) AND (reviewed_at IS NULL) AND (reviewed_by IS NULL) AND (created_shop_id IS NULL)) OR ((status = 'rejected'::text) AND (reviewed_at IS NOT NULL) AND (reviewed_by IS NOT NULL) AND (created_shop_id IS NULL)) OR ((status = 'approved'::text) AND (reviewed_at IS NOT NULL) AND (reviewed_by IS NOT NULL) AND (created_shop_id IS NOT NULL)))),
constraint shop_branch_requests_status_check CHECK ((status = ANY (ARRAY['pending'::text, 'approved'::text, 'rejected'::text]))));

create table if not exists public.shop_contacts (id uuid default gen_random_uuid() not null,
shop_id uuid not null,
type text not null,
value text not null,
is_primary boolean default false not null,
created_at timestamp with time zone default now() not null,
constraint shop_contacts_pkey PRIMARY KEY (id),
constraint shop_contacts_type_check CHECK ((type = ANY (ARRAY['phone'::text, 'whatsapp'::text, 'telegram'::text, 'facebook'::text, 'instagram'::text, 'website'::text]))));

create table if not exists public.shop_products (id uuid default gen_random_uuid() not null,
shop_id uuid not null,
product_id uuid not null,
variant_id uuid,
price numeric(14,2) not null,
currency text default 'USD'::text not null,
condition item_condition default 'new'::item_condition not null,
availability availability_status default 'in_stock'::availability_status not null,
note text,
is_active boolean default true not null,
price_updated_at timestamp with time zone default now() not null,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
entered_price numeric(14,2),
entered_currency text,
exchange_rate numeric(18,6),
exchange_rate_source text,
exchange_rate_at timestamp with time zone,
constraint shop_products_currency_check CHECK ((currency = 'USD'::text)),
constraint shop_products_entered_currency_check CHECK (((entered_currency IS NULL) OR (entered_currency = ANY (ARRAY['USD'::text, 'SYP'::text])))),
constraint shop_products_entered_price_pair_check CHECK (((entered_price IS NULL) = (entered_currency IS NULL))),
constraint shop_products_pkey PRIMARY KEY (id),
constraint shop_products_price_check CHECK ((price > (0)::numeric)),
constraint shop_products_syp_conversion_check CHECK (((entered_currency IS DISTINCT FROM 'SYP'::text) OR ((exchange_rate IS NOT NULL) AND (exchange_rate > (0)::numeric) AND (exchange_rate_source IS NOT NULL) AND (exchange_rate_at IS NOT NULL)))));

create table if not exists public.shop_subscriptions (id uuid default gen_random_uuid() not null,
root_shop_id uuid not null,
owner_id uuid not null,
plan_code text not null,
status text not null,
starts_at timestamp with time zone not null,
ends_at timestamp with time zone not null,
is_current boolean default true not null,
created_by uuid,
admin_note text,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint shop_subscriptions_pkey PRIMARY KEY (id),
constraint shop_subscriptions_plan_code_check CHECK ((plan_code = ANY (ARRAY['trial'::text, 'monthly'::text, 'yearly'::text]))),
constraint shop_subscriptions_plan_status_check CHECK ((((plan_code = 'trial'::text) AND (status = ANY (ARRAY['trialing'::text, 'expired'::text, 'cancelled'::text]))) OR ((plan_code = ANY (ARRAY['monthly'::text, 'yearly'::text])) AND (status = ANY (ARRAY['active'::text, 'expired'::text, 'cancelled'::text]))))),
constraint shop_subscriptions_status_check CHECK ((status = ANY (ARRAY['trialing'::text, 'active'::text, 'expired'::text, 'cancelled'::text]))),
constraint shop_subscriptions_valid_period CHECK ((ends_at > starts_at)));

create table if not exists public.shops (id uuid default gen_random_uuid() not null,
owner_id uuid not null,
name text not null,
description text,
logo_url text,
governorate_id smallint,
address text,
location geography(Point,4326),
opening_hours jsonb,
is_verified boolean default false not null,
status shop_status default 'active'::shop_status not null,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
is_demo boolean default false not null,
city text,
area text,
parent_shop_id uuid,
root_shop_id uuid not null,
constraint shops_hierarchy_consistency_check CHECK ((((parent_shop_id IS NULL) AND (root_shop_id = id)) OR ((parent_shop_id IS NOT NULL) AND (parent_shop_id = root_shop_id) AND (root_shop_id <> id)))),
constraint shops_pkey PRIMARY KEY (id));

create table if not exists public.subscription_payment_requests (id uuid default gen_random_uuid() not null,
owner_id uuid not null,
root_shop_id uuid not null,
plan_code text not null,
payment_method text not null,
status text not null,
amount_syp numeric(14,2),
transaction_reference text,
wallet_number_snapshot text,
wallet_name_snapshot text,
whatsapp_number_snapshot text,
instructions_snapshot text,
admin_note text,
reviewed_by uuid,
reviewed_at timestamp with time zone,
subscription_id uuid,
created_at timestamp with time zone default now() not null,
updated_at timestamp with time zone default now() not null,
constraint subscription_payment_requests_amount_check CHECK (((amount_syp IS NULL) OR (amount_syp > (0)::numeric))),
constraint subscription_payment_requests_payment_method_check CHECK ((payment_method = ANY (ARRAY['shamcash'::text, 'whatsapp'::text]))),
constraint subscription_payment_requests_pkey PRIMARY KEY (id),
constraint subscription_payment_requests_plan_code_check CHECK ((plan_code = ANY (ARRAY['monthly'::text, 'yearly'::text]))),
constraint subscription_payment_requests_reference_check CHECK ((((payment_method = 'shamcash'::text) AND (transaction_reference IS NOT NULL) AND (length(btrim(transaction_reference)) > 0)) OR ((payment_method = 'whatsapp'::text) AND (transaction_reference IS NULL)))),
constraint subscription_payment_requests_review_state_check CHECK ((((status = ANY (ARRAY['approved'::text, 'rejected'::text])) AND (reviewed_at IS NOT NULL) AND (reviewed_by IS NOT NULL)) OR ((status = ANY (ARRAY['pending_review'::text, 'pending_contact'::text])) AND (reviewed_at IS NULL) AND (reviewed_by IS NULL)))),
constraint subscription_payment_requests_status_check CHECK ((status = ANY (ARRAY['pending_review'::text, 'pending_contact'::text, 'approved'::text, 'rejected'::text]))));

create table if not exists public.subscription_payment_settings (id smallint default 1 not null,
shamcash_enabled boolean default false not null,
shamcash_wallet_number text,
shamcash_account_name text,
whatsapp_enabled boolean default false not null,
whatsapp_number text,
transfer_instructions text,
monthly_price_syp numeric(14,2),
yearly_price_syp numeric(14,2),
updated_by uuid,
updated_at timestamp with time zone default now() not null,
constraint subscription_payment_settings_id_check CHECK ((id = 1)),
constraint subscription_payment_settings_monthly_price_check CHECK (((monthly_price_syp IS NULL) OR (monthly_price_syp > (0)::numeric))),
constraint subscription_payment_settings_pkey PRIMARY KEY (id),
constraint subscription_payment_settings_yearly_price_check CHECK (((yearly_price_syp IS NULL) OR (yearly_price_syp > (0)::numeric))));

create table if not exists public.syrian_admin_areas (id text not null,
governorate_id smallint not null,
parent_id text,
level text not null,
name_ar text not null,
name_en text not null,
latitude numeric(9,6) not null,
longitude numeric(9,6) not null,
aliases jsonb default '[]'::jsonb not null,
source_version text not null,
created_at timestamp with time zone default now() not null,
constraint syrian_admin_areas_latitude_check CHECK (((latitude >= ('-90'::integer)::numeric) AND (latitude <= (90)::numeric))),
constraint syrian_admin_areas_level_check CHECK ((level = ANY (ARRAY['district'::text, 'subdistrict'::text]))),
constraint syrian_admin_areas_longitude_check CHECK (((longitude >= ('-180'::integer)::numeric) AND (longitude <= (180)::numeric))),
constraint syrian_admin_areas_parent_level_check CHECK ((((level = 'district'::text) AND (parent_id IS NULL)) OR ((level = 'subdistrict'::text) AND (parent_id IS NOT NULL)))),
constraint syrian_admin_areas_pkey PRIMARY KEY (id));

-- Foreign keys
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='accessory_compatibility_accessory_id_fkey' and conrelid='public.accessory_compatibility'::regclass) then
  alter table public.accessory_compatibility add constraint accessory_compatibility_accessory_id_fkey FOREIGN KEY (accessory_id) REFERENCES products(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='accessory_compatibility_phone_id_fkey' and conrelid='public.accessory_compatibility'::regclass) then
  alter table public.accessory_compatibility add constraint accessory_compatibility_phone_id_fkey FOREIGN KEY (phone_id) REFERENCES products(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='admins_user_id_fkey' and conrelid='public.admins'::regclass) then
  alter table public.admins add constraint admins_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='categories_parent_id_fkey' and conrelid='public.categories'::regclass) then
  alter table public.categories add constraint categories_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES categories(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='merchant_trial_claims_owner_id_fkey' and conrelid='public.merchant_trial_claims'::regclass) then
  alter table public.merchant_trial_claims add constraint merchant_trial_claims_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='merchant_trial_claims_root_shop_id_fkey' and conrelid='public.merchant_trial_claims'::regclass) then
  alter table public.merchant_trial_claims add constraint merchant_trial_claims_root_shop_id_fkey FOREIGN KEY (root_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='operator_services_operator_id_fkey' and conrelid='public.operator_services'::regclass) then
  alter table public.operator_services add constraint operator_services_operator_id_fkey FOREIGN KEY (operator_id) REFERENCES mobile_operators(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='order_items_offer_id_fkey' and conrelid='public.order_items'::regclass) then
  alter table public.order_items add constraint order_items_offer_id_fkey FOREIGN KEY (offer_id) REFERENCES shop_products(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='order_items_order_id_fkey' and conrelid='public.order_items'::regclass) then
  alter table public.order_items add constraint order_items_order_id_fkey FOREIGN KEY (order_id) REFERENCES orders(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='order_items_product_id_fkey' and conrelid='public.order_items'::regclass) then
  alter table public.order_items add constraint order_items_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='order_items_variant_id_fkey' and conrelid='public.order_items'::regclass) then
  alter table public.order_items add constraint order_items_variant_id_fkey FOREIGN KEY (variant_id) REFERENCES product_variants(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='orders_buyer_id_fkey' and conrelid='public.orders'::regclass) then
  alter table public.orders add constraint orders_buyer_id_fkey FOREIGN KEY (buyer_id) REFERENCES auth.users(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='orders_seller_id_fkey' and conrelid='public.orders'::regclass) then
  alter table public.orders add constraint orders_seller_id_fkey FOREIGN KEY (seller_id) REFERENCES auth.users(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='orders_shop_id_fkey' and conrelid='public.orders'::regclass) then
  alter table public.orders add constraint orders_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='product_requests_category_id_fkey' and conrelid='public.product_requests'::regclass) then
  alter table public.product_requests add constraint product_requests_category_id_fkey FOREIGN KEY (category_id) REFERENCES categories(id);
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='product_requests_product_id_fkey' and conrelid='public.product_requests'::regclass) then
  alter table public.product_requests add constraint product_requests_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='product_requests_requested_by_fkey' and conrelid='public.product_requests'::regclass) then
  alter table public.product_requests add constraint product_requests_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES auth.users(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='product_requests_shop_id_fkey' and conrelid='public.product_requests'::regclass) then
  alter table public.product_requests add constraint product_requests_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='product_variants_product_id_fkey' and conrelid='public.product_variants'::regclass) then
  alter table public.product_variants add constraint product_variants_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='products_brand_id_fkey' and conrelid='public.products'::regclass) then
  alter table public.products add constraint products_brand_id_fkey FOREIGN KEY (brand_id) REFERENCES brands(id);
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='products_category_id_fkey' and conrelid='public.products'::regclass) then
  alter table public.products add constraint products_category_id_fkey FOREIGN KEY (category_id) REFERENCES categories(id);
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='products_created_by_fkey' and conrelid='public.products'::regclass) then
  alter table public.products add constraint products_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='profiles_governorate_id_fkey' and conrelid='public.profiles'::regclass) then
  alter table public.profiles add constraint profiles_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES governorates(id);
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='profiles_id_fkey' and conrelid='public.profiles'::regclass) then
  alter table public.profiles add constraint profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='profiles_preferred_area_id_fkey' and conrelid='public.profiles'::regclass) then
  alter table public.profiles add constraint profiles_preferred_area_id_fkey FOREIGN KEY (preferred_area_id) REFERENCES syrian_admin_areas(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_branch_requests_created_shop_id_fkey' and conrelid='public.shop_branch_requests'::regclass) then
  alter table public.shop_branch_requests add constraint shop_branch_requests_created_shop_id_fkey FOREIGN KEY (created_shop_id) REFERENCES shops(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_branch_requests_governorate_id_fkey' and conrelid='public.shop_branch_requests'::regclass) then
  alter table public.shop_branch_requests add constraint shop_branch_requests_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES governorates(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_branch_requests_owner_id_fkey' and conrelid='public.shop_branch_requests'::regclass) then
  alter table public.shop_branch_requests add constraint shop_branch_requests_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_branch_requests_reviewed_by_fkey' and conrelid='public.shop_branch_requests'::regclass) then
  alter table public.shop_branch_requests add constraint shop_branch_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES auth.users(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_branch_requests_root_shop_id_fkey' and conrelid='public.shop_branch_requests'::regclass) then
  alter table public.shop_branch_requests add constraint shop_branch_requests_root_shop_id_fkey FOREIGN KEY (root_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_contacts_shop_id_fkey' and conrelid='public.shop_contacts'::regclass) then
  alter table public.shop_contacts add constraint shop_contacts_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_products_product_id_fkey' and conrelid='public.shop_products'::regclass) then
  alter table public.shop_products add constraint shop_products_product_id_fkey FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_products_shop_id_fkey' and conrelid='public.shop_products'::regclass) then
  alter table public.shop_products add constraint shop_products_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_products_variant_id_product_id_fkey' and conrelid='public.shop_products'::regclass) then
  alter table public.shop_products add constraint shop_products_variant_id_product_id_fkey FOREIGN KEY (variant_id, product_id) REFERENCES product_variants(id, product_id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_subscriptions_created_by_fkey' and conrelid='public.shop_subscriptions'::regclass) then
  alter table public.shop_subscriptions add constraint shop_subscriptions_created_by_fkey FOREIGN KEY (created_by) REFERENCES auth.users(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_subscriptions_owner_id_fkey' and conrelid='public.shop_subscriptions'::regclass) then
  alter table public.shop_subscriptions add constraint shop_subscriptions_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shop_subscriptions_root_shop_id_fkey' and conrelid='public.shop_subscriptions'::regclass) then
  alter table public.shop_subscriptions add constraint shop_subscriptions_root_shop_id_fkey FOREIGN KEY (root_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shops_governorate_id_fkey' and conrelid='public.shops'::regclass) then
  alter table public.shops add constraint shops_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES governorates(id);
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shops_owner_id_fkey' and conrelid='public.shops'::regclass) then
  alter table public.shops add constraint shops_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shops_parent_shop_id_fkey' and conrelid='public.shops'::regclass) then
  alter table public.shops add constraint shops_parent_shop_id_fkey FOREIGN KEY (parent_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='shops_root_shop_id_fkey' and conrelid='public.shops'::regclass) then
  alter table public.shops add constraint shops_root_shop_id_fkey FOREIGN KEY (root_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='subscription_payment_requests_owner_id_fkey' and conrelid='public.subscription_payment_requests'::regclass) then
  alter table public.subscription_payment_requests add constraint subscription_payment_requests_owner_id_fkey FOREIGN KEY (owner_id) REFERENCES auth.users(id) ON DELETE CASCADE;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='subscription_payment_requests_reviewed_by_fkey' and conrelid='public.subscription_payment_requests'::regclass) then
  alter table public.subscription_payment_requests add constraint subscription_payment_requests_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES auth.users(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='subscription_payment_requests_root_shop_id_fkey' and conrelid='public.subscription_payment_requests'::regclass) then
  alter table public.subscription_payment_requests add constraint subscription_payment_requests_root_shop_id_fkey FOREIGN KEY (root_shop_id) REFERENCES shops(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='subscription_payment_requests_subscription_id_fkey' and conrelid='public.subscription_payment_requests'::regclass) then
  alter table public.subscription_payment_requests add constraint subscription_payment_requests_subscription_id_fkey FOREIGN KEY (subscription_id) REFERENCES shop_subscriptions(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='subscription_payment_settings_updated_by_fkey' and conrelid='public.subscription_payment_settings'::regclass) then
  alter table public.subscription_payment_settings add constraint subscription_payment_settings_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES auth.users(id) ON DELETE SET NULL;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='syrian_admin_areas_governorate_id_fkey' and conrelid='public.syrian_admin_areas'::regclass) then
  alter table public.syrian_admin_areas add constraint syrian_admin_areas_governorate_id_fkey FOREIGN KEY (governorate_id) REFERENCES governorates(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;
do $jawal_fk$ begin
 if not exists (select 1 from pg_constraint where conname='syrian_admin_areas_parent_id_fkey' and conrelid='public.syrian_admin_areas'::regclass) then
  alter table public.syrian_admin_areas add constraint syrian_admin_areas_parent_id_fkey FOREIGN KEY (parent_id) REFERENCES syrian_admin_areas(id) ON DELETE RESTRICT;
 end if;
end $jawal_fk$;

-- Indexes
create index if not exists accessory_compat_phone_idx ON public.accessory_compatibility USING btree (phone_id);
create index if not exists categories_parent_idx ON public.categories USING btree (parent_id);
create unique index if not exists exchange_rates_one_active_real_pair ON public.exchange_rates USING btree (base_currency, quote_currency) WHERE ((is_active = true) AND (is_demo = false));
create index if not exists exchange_rates_pair_captured_idx ON public.exchange_rates USING btree (base_currency, quote_currency, captured_at DESC);
create index if not exists operator_services_operator_id_idx ON public.operator_services USING btree (operator_id);
create index if not exists operator_services_public_idx ON public.operator_services USING btree (operator_id, is_published) WHERE (is_demo = false);
create index if not exists order_items_offer_id_idx ON public.order_items USING btree (offer_id);
create index if not exists order_items_variant_id_idx ON public.order_items USING btree (variant_id);
create index if not exists order_items_product_id_idx ON public.order_items USING btree (product_id);
create index if not exists order_items_order_id_idx ON public.order_items USING btree (order_id);
create index if not exists orders_shop_id_idx ON public.orders USING btree (shop_id);
create index if not exists orders_buyer_created_idx ON public.orders USING btree (buyer_id, created_at DESC);
create index if not exists orders_seller_status_created_idx ON public.orders USING btree (seller_id, status, created_at DESC);
create index if not exists product_requests_product_idx ON public.product_requests USING btree (product_id);
create index if not exists product_requests_shop_idx ON public.product_requests USING btree (shop_id);
create index if not exists product_requests_category_idx ON public.product_requests USING btree (category_id);
create index if not exists product_requests_user_idx ON public.product_requests USING btree (requested_by);
create index if not exists product_requests_status_idx ON public.product_requests USING btree (status);
create index if not exists products_name_trgm_idx ON public.products USING gin (name gin_trgm_ops);
create index if not exists products_category_idx ON public.products USING btree (category_id);
create index if not exists products_created_by_idx ON public.products USING btree (created_by);
create unique index if not exists products_brand_name_uniq ON public.products USING btree (COALESCE(brand_id, 0), lower(name));
create index if not exists products_brand_idx ON public.products USING btree (brand_id);
create index if not exists profiles_governorate_id_idx ON public.profiles USING btree (governorate_id);
create index if not exists profiles_preferred_area_id_idx ON public.profiles USING btree (preferred_area_id);
create index if not exists shop_branch_requests_created_shop_idx ON public.shop_branch_requests USING btree (created_shop_id);
create index if not exists shop_branch_requests_root_idx ON public.shop_branch_requests USING btree (root_shop_id);
create index if not exists shop_branch_requests_pending_idx ON public.shop_branch_requests USING btree (created_at) WHERE (status = 'pending'::text);
create index if not exists shop_branch_requests_governorate_idx ON public.shop_branch_requests USING btree (governorate_id);
create index if not exists shop_branch_requests_owner_idx ON public.shop_branch_requests USING btree (owner_id, created_at DESC);
create index if not exists shop_branch_requests_reviewed_by_idx ON public.shop_branch_requests USING btree (reviewed_by);
create index if not exists shop_contacts_shop_idx ON public.shop_contacts USING btree (shop_id);
create index if not exists shop_products_variant_product_idx ON public.shop_products USING btree (variant_id, product_id);
create index if not exists shop_products_product_idx ON public.shop_products USING btree (product_id);
create unique index if not exists shop_products_uniq ON public.shop_products USING btree (shop_id, product_id, COALESCE(variant_id, '00000000-0000-0000-0000-000000000000'::uuid), condition);
create index if not exists shop_products_variant_idx ON public.shop_products USING btree (variant_id);
create index if not exists shop_subscriptions_created_by_idx ON public.shop_subscriptions USING btree (created_by);
create index if not exists shop_subscriptions_owner_idx ON public.shop_subscriptions USING btree (owner_id);
create unique index if not exists shop_subscriptions_one_current_per_root ON public.shop_subscriptions USING btree (root_shop_id) WHERE is_current;
create index if not exists shop_subscriptions_root_history_idx ON public.shop_subscriptions USING btree (root_shop_id);
create index if not exists shop_subscriptions_expiry_idx ON public.shop_subscriptions USING btree (ends_at) WHERE is_current;
create index if not exists shops_root_shop_idx ON public.shops USING btree (root_shop_id);
create index if not exists shops_governorate_idx ON public.shops USING btree (governorate_id);
create index if not exists shops_location_idx ON public.shops USING gist (location);
create index if not exists shops_owner_idx ON public.shops USING btree (owner_id);
create index if not exists shops_parent_shop_idx ON public.shops USING btree (parent_shop_id) WHERE (parent_shop_id IS NOT NULL);
create unique index if not exists subscription_payment_requests_one_pending_per_root_uidx ON public.subscription_payment_requests USING btree (root_shop_id) WHERE (status = ANY (ARRAY['pending_review'::text, 'pending_contact'::text]));
create index if not exists subscription_payment_requests_status_created_idx ON public.subscription_payment_requests USING btree (status, created_at);
create index if not exists subscription_payment_requests_reviewed_by_idx ON public.subscription_payment_requests USING btree (reviewed_by);
create index if not exists subscription_payment_requests_root_shop_idx ON public.subscription_payment_requests USING btree (root_shop_id);
create index if not exists subscription_payment_requests_owner_created_idx ON public.subscription_payment_requests USING btree (owner_id, created_at DESC);
create index if not exists subscription_payment_requests_subscription_idx ON public.subscription_payment_requests USING btree (subscription_id);
create unique index if not exists subscription_payment_requests_transfer_reference_uidx ON public.subscription_payment_requests USING btree (lower(btrim(transaction_reference))) WHERE (transaction_reference IS NOT NULL);
create index if not exists subscription_payment_settings_updated_by_idx ON public.subscription_payment_settings USING btree (updated_by);
create index if not exists syrian_admin_areas_parent_idx ON public.syrian_admin_areas USING btree (parent_id, level, name_ar);
create index if not exists syrian_admin_areas_governorate_level_idx ON public.syrian_admin_areas USING btree (governorate_id, level, name_ar);

-- Functions
CREATE OR REPLACE FUNCTION private.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.admins
    WHERE user_id = (SELECT auth.uid())
  );
$function$
;

CREATE OR REPLACE FUNCTION private.issue_first_merchant_trial()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_claimed_owner uuid; v_start timestamptz:=now(); v_end timestamptz:=now()+interval '90 days';
begin
 if new.parent_shop_id is not null or new.is_demo or auth.uid() is null or auth.uid()<>new.owner_id
  or not exists(select 1 from public.profiles p where p.id=new.owner_id and p.account_type='merchant') then
  return new;
 end if;
 insert into public.merchant_trial_claims(owner_id,root_shop_id,trial_starts_at,trial_ends_at)
 values(new.owner_id,new.id,v_start,v_end) on conflict(owner_id) do nothing returning owner_id into v_claimed_owner;
 if v_claimed_owner is not null then
  insert into public.shop_subscriptions(root_shop_id,owner_id,plan_code,status,starts_at,ends_at,is_current,created_by)
  values(new.id,new.owner_id,'trial','trialing',v_start,v_end,true,new.owner_id);
 end if;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION private.shop_has_active_subscription(p_root_shop_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(
  select 1
  from public.shops root
  join public.shop_subscriptions ss on ss.root_shop_id=root.id
  where root.id=p_root_shop_id
   and root.parent_shop_id is null
   and root.status='active'
   and not root.is_demo
   and ss.is_current
   and ss.status in ('trialing','active')
   and ss.starts_at<=now()
   and ss.ends_at>now()
 );
$function$
;

CREATE OR REPLACE FUNCTION public.admin_activate_shop_subscription(p_root_shop_id uuid, p_plan_code text, p_admin_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_owner_id uuid; v_subscription_id uuid; v_start timestamptz := now(); v_base_end timestamptz; v_end timestamptz;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_plan_code not in ('monthly','yearly') then raise exception 'plan must be monthly or yearly'; end if;
 if p_admin_note is not null and char_length(p_admin_note) > 1000 then raise exception 'admin note is too long'; end if;
 select s.owner_id into v_owner_id from public.shops s where s.id = p_root_shop_id and s.parent_shop_id is null and not s.is_demo for update;
 if not found then raise exception 'root shop not found'; end if;
 select max(ss.ends_at) into v_base_end from public.shop_subscriptions ss where ss.root_shop_id = p_root_shop_id and ss.is_current and ss.status in ('trialing','active') and ss.ends_at > v_start;
 update public.shop_subscriptions set is_current = false, status = case when ends_at > now() then 'cancelled' else 'expired' end, updated_at = now() where root_shop_id = p_root_shop_id and is_current;
 v_end := greatest(v_start, coalesce(v_base_end, v_start)) + case when p_plan_code = 'monthly' then interval '30 days' else interval '365 days' end;
 insert into public.shop_subscriptions(root_shop_id, owner_id, plan_code, status, starts_at, ends_at, is_current, created_by, admin_note)
 values(p_root_shop_id, v_owner_id, p_plan_code, 'active', v_start, v_end, true, auth.uid(), nullif(btrim(p_admin_note), '')) returning id into v_subscription_id;
 return v_subscription_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.admin_list_merchants()
 RETURNS TABLE(user_id uuid, display_name text, phone text, created_at timestamp with time zone, shops_count bigint)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.is_admin() then
    raise exception 'not authorized';
  end if;

  return query
  select p.id, p.display_name, p.phone, p.created_at,
         count(s.id)::bigint as shops_count
  from public.profiles p
  left join public.shops s on s.owner_id = p.id
  where p.account_type = 'merchant'
  group by p.id, p.display_name, p.phone, p.created_at
  order by p.created_at desc;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.admin_review_product_request(p_request_id uuid, p_action text, p_category_id integer DEFAULT NULL::integer, p_admin_note text DEFAULT NULL::text)
 RETURNS TABLE(request_id uuid, product_id uuid, status request_status)
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
$function$
;

CREATE OR REPLACE FUNCTION public.admin_review_shop_branch_request(p_request_id uuid, p_action text, p_admin_note text DEFAULT NULL::text)
 RETURNS TABLE(request_id uuid, status text, created_shop_id uuid)
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_request public.shop_branch_requests%rowtype; v_shop_id uuid;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_action not in ('approve','reject') then raise exception 'action must be approve or reject'; end if;
 if p_admin_note is not null and char_length(p_admin_note)>1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.shop_branch_requests r where r.id=p_request_id for update;
 if not found then raise exception 'branch request not found'; end if;
 if v_request.status<>'pending' then raise exception 'this request has already been reviewed'; end if;
 if p_action='reject' then
  update public.shop_branch_requests set status='rejected',
   admin_note=coalesce(nullif(btrim(p_admin_note),''),'تم رفض طلب الفرع'),
   reviewed_by=auth.uid(),reviewed_at=now(),updated_at=now() where id=p_request_id;
  return query select p_request_id,'rejected'::text,null::uuid; return;
 end if;
 if not exists(select 1 from public.shops s where s.id=v_request.root_shop_id
  and s.parent_shop_id is null and s.owner_id=v_request.owner_id and not s.is_demo and s.status='active') then
  raise exception 'root shop is no longer valid';
 end if;
 if not private.shop_has_active_subscription(v_request.root_shop_id) then
  raise exception 'the root shop subscription is not active';
 end if;
 insert into public.shops(owner_id,name,description,governorate_id,address,location,city,area,parent_shop_id,root_shop_id)
 values(v_request.owner_id,'فرع',v_request.description,v_request.governorate_id,v_request.address,
  v_request.location,v_request.city,v_request.area,v_request.root_shop_id,v_request.root_shop_id)
 returning id into v_shop_id;
 if v_request.phone is not null and btrim(v_request.phone)<>'' then
  insert into public.shop_contacts(shop_id,type,value,is_primary) values(v_shop_id,'phone',btrim(v_request.phone),true);
 end if;
 if v_request.whatsapp is not null and btrim(v_request.whatsapp)<>'' then
  insert into public.shop_contacts(shop_id,type,value,is_primary) values(v_shop_id,'whatsapp',btrim(v_request.whatsapp),true);
 end if;
 update public.shop_branch_requests set status='approved',admin_note=nullif(btrim(p_admin_note),''),
  reviewed_by=auth.uid(),reviewed_at=now(),created_shop_id=v_shop_id,updated_at=now()
 where id=p_request_id;
 return query select p_request_id,'approved'::text,v_shop_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.admin_review_subscription_payment_request(p_request_id uuid, p_action text, p_admin_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_request public.subscription_payment_requests%rowtype; v_subscription_id uuid;
begin
 if auth.uid() is null or not private.is_admin() then raise exception 'not authorized'; end if;
 if p_action not in ('approve','reject') then raise exception 'invalid action'; end if;
 if p_admin_note is not null and char_length(p_admin_note) > 1000 then raise exception 'admin note is too long'; end if;
 select * into v_request from public.subscription_payment_requests where id = p_request_id for update;
 if not found then raise exception 'payment request not found'; end if;
 if v_request.status not in ('pending_review','pending_contact') then raise exception 'payment request has already been reviewed'; end if;
 if p_action = 'approve' then
  v_subscription_id := public.admin_activate_shop_subscription(v_request.root_shop_id, v_request.plan_code, 'طلب دفع ' || left(v_request.id::text, 8) || case when nullif(btrim(p_admin_note), '') is null then '' else ' — ' || btrim(p_admin_note) end);
  update public.subscription_payment_requests set status = 'approved', admin_note = nullif(btrim(p_admin_note), ''), reviewed_by = auth.uid(), reviewed_at = now(), subscription_id = v_subscription_id, updated_at = now() where id = p_request_id;
  return v_subscription_id;
 else
  update public.subscription_payment_requests set status = 'rejected', admin_note = nullif(btrim(p_admin_note), ''), reviewed_by = auth.uid(), reviewed_at = now(), updated_at = now() where id = p_request_id;
  return null;
 end if;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.admin_set_usd_syp_rate(p_rate numeric, p_source text, p_captured_at timestamp with time zone)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_id uuid;
begin
  if not private.is_admin() then
    raise exception 'not authorized';
  end if;

  if p_rate is null or p_rate <= 0 then
    raise exception 'exchange rate must be greater than zero';
  end if;
  if p_source is null or length(btrim(p_source)) = 0 then
    raise exception 'exchange rate source is required';
  end if;
  if p_captured_at is null then
    raise exception 'exchange rate timestamp is required';
  end if;

  update public.exchange_rates
     set is_active = false
   where base_currency = 'USD'
     and quote_currency = 'SYP'
     and is_active = true
     and is_demo = false;

  insert into public.exchange_rates
    (base_currency, quote_currency, rate, source, captured_at, is_active, is_demo)
  values
    ('USD', 'SYP', p_rate, btrim(p_source), p_captured_at, true, false)
  returning id into v_id;

  return v_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.customer_cancel_shop_order(p_order_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.buyer_id <> auth.uid() then
    raise exception 'الطلب غير موجود أو لا تملك صلاحية إلغائه.';
  end if;

  if v_order.status <> 'pending' then
    raise exception 'يمكن إلغاء الطلب قبل موافقة المتجر فقط.';
  end if;

  update public.orders
  set status = 'cancelled', updated_at = now(), status_updated_at = now()
  where id = p_order_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.enforce_order_shop_subscription()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_root_shop_id uuid; v_status public.shop_status; v_is_demo boolean;
begin
 select s.root_shop_id,s.status,s.is_demo into v_root_shop_id,v_status,v_is_demo
 from public.shops s where s.id=new.shop_id;
 if not found or v_status<>'active' or v_is_demo or not private.shop_has_active_subscription(v_root_shop_id) then
  raise exception 'هذا المتجر غير متاح لاستقبال الطلبات حالياً.';
 end if;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.get_nearby_offers(p_product_id uuid, p_lat double precision DEFAULT NULL::double precision, p_lng double precision DEFAULT NULL::double precision, p_radius_km numeric DEFAULT NULL::numeric, p_min_price numeric DEFAULT NULL::numeric, p_max_price numeric DEFAULT NULL::numeric, p_currency text DEFAULT NULL::text, p_condition item_condition DEFAULT NULL::item_condition, p_in_stock_only boolean DEFAULT false, p_sort text DEFAULT 'distance'::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS TABLE(offer_id uuid, shop_id uuid, shop_name text, shop_logo_url text, is_verified boolean, variant_id uuid, variant_label text, price numeric, currency text, condition item_condition, availability availability_status, price_updated_at timestamp with time zone, distance_km numeric, shop_lat double precision, shop_lng double precision, primary_phone text, whatsapp text)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT
    sp.id, s.id, s.name, s.logo_url, s.is_verified,
    sp.variant_id, v.label, sp.price, sp.currency, sp.condition, sp.availability,
    sp.price_updated_at,
    CASE WHEN p_lat IS NULL OR p_lng IS NULL OR s.location IS NULL THEN NULL
      ELSE round((st_distance(s.location, me.pt) / 1000)::numeric, 2) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_y(s.location::geometry) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_x(s.location::geometry) END,
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'phone' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'whatsapp' ORDER BY c.is_primary DESC, c.created_at LIMIT 1)
  FROM shop_products sp
  JOIN shops s ON s.id = sp.shop_id
  LEFT JOIN product_variants v ON v.id = sp.variant_id
  CROSS JOIN me
  WHERE sp.product_id = p_product_id
    AND sp.is_active
    AND s.status = 'active'
    AND (p_radius_km IS NULL OR (
      p_lat IS NOT NULL AND p_lng IS NOT NULL AND s.location IS NOT NULL
      AND st_dwithin(s.location, me.pt, p_radius_km * 1000)
    ))
    AND (p_min_price IS NULL OR sp.price >= p_min_price)
    AND (p_max_price IS NULL OR sp.price <= p_max_price)
    AND (p_currency IS NULL OR sp.currency = p_currency)
    AND (p_condition IS NULL OR sp.condition = p_condition)
    AND (NOT p_in_stock_only OR sp.availability <> 'out_of_stock')
  ORDER BY
    CASE WHEN p_sort = 'price' THEN sp.price END ASC NULLS LAST,
    CASE WHEN p_lat IS NOT NULL AND p_lng IS NOT NULL THEN st_distance(s.location, me.pt) END ASC NULLS LAST,
    s.name
  LIMIT p_limit OFFSET p_offset;
$function$
;

CREATE OR REPLACE FUNCTION public.get_nearby_products(p_lat double precision DEFAULT NULL::double precision, p_lng double precision DEFAULT NULL::double precision, p_radius_km numeric DEFAULT NULL::numeric, p_category_id integer DEFAULT NULL::integer, p_brand_id integer DEFAULT NULL::integer, p_search text DEFAULT NULL::text, p_limit integer DEFAULT 50, p_offset integer DEFAULT 0)
 RETURNS TABLE(product_id uuid, name text, brand_name text, image_url text, category_id integer, offers_count bigint, min_price_syp numeric, min_price_usd numeric, nearest_km numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT
    p.id, p.name, b.name, p.image_url, p.category_id,
    count(*),
    min(sp.price) FILTER (WHERE sp.currency = 'SYP'),
    min(sp.price) FILTER (WHERE sp.currency = 'USD'),
    CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE round((min(st_distance(s.location, me.pt)) / 1000)::numeric, 2) END
  FROM products p
  JOIN shop_products sp ON sp.product_id = p.id
  JOIN shops s ON s.id = sp.shop_id
  LEFT JOIN brands b ON b.id = p.brand_id
  CROSS JOIN me
  WHERE p.status = 'approved'
    AND sp.is_active
    AND s.status = 'active'
    AND (p_radius_km IS NULL OR (
      p_lat IS NOT NULL AND p_lng IS NOT NULL AND s.location IS NOT NULL
      AND st_dwithin(s.location, me.pt, p_radius_km * 1000)
    ))
    AND (p_category_id IS NULL OR p.category_id = p_category_id
      OR p.category_id IN (SELECT c.id FROM categories c WHERE c.parent_id = p_category_id))
    AND (p_brand_id IS NULL OR p.brand_id = p_brand_id)
    AND (p_search IS NULL OR p.name ILIKE '%' || p_search || '%')
  GROUP BY p.id, b.name
  ORDER BY min(st_distance(s.location, me.pt)) ASC NULLS LAST, p.name
  LIMIT p_limit OFFSET p_offset;
$function$
;

CREATE OR REPLACE FUNCTION public.get_public_shop_directory(p_lat double precision DEFAULT NULL::double precision, p_lng double precision DEFAULT NULL::double precision)
 RETURNS TABLE(shop_id uuid, name text, description text, logo_url text, governorate_name text, city text, area text, address text, is_verified boolean, lat double precision, lng double precision, phone text, whatsapp text, distance_km numeric, opening_hours jsonb)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public', 'extensions'
AS $function$
  WITH me AS (
    SELECT CASE WHEN p_lat IS NULL OR p_lng IS NULL THEN NULL
      ELSE st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography END AS pt
  )
  SELECT
    s.id, s.name, s.description, s.logo_url, g.name_ar,
    s.city, s.area, s.address, s.is_verified,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_y(s.location::geometry) END,
    CASE WHEN s.location IS NULL THEN NULL ELSE st_x(s.location::geometry) END,
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'phone' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    (SELECT c.value FROM shop_contacts c WHERE c.shop_id = s.id AND c.type = 'whatsapp' ORDER BY c.is_primary DESC, c.created_at LIMIT 1),
    CASE WHEN p_lat IS NULL OR p_lng IS NULL OR s.location IS NULL THEN NULL
      ELSE round((st_distance(s.location, me.pt) / 1000)::numeric, 2) END,
    s.opening_hours
  FROM shops s
  LEFT JOIN governorates g ON g.id = s.governorate_id
  CROSS JOIN me
  WHERE s.status = 'active' AND NOT s.is_demo
  ORDER BY
    CASE WHEN p_lat IS NOT NULL AND p_lng IS NOT NULL THEN st_distance(s.location, me.pt) END ASC NULLS LAST,
    s.name;
$function$
;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  insert into public.profiles (id, display_name, phone, account_type, preferred_currency, governorate_id)
  values (
    new.id,
    nullif(new.raw_user_meta_data ->> 'display_name', ''),
    nullif(new.raw_user_meta_data ->> 'phone', ''),
    case when new.raw_user_meta_data ->> 'account_type' = 'merchant' then 'merchant' else 'customer' end,
    case when new.raw_user_meta_data ->> 'preferred_currency' = 'SYP' then 'SYP' else 'USD' end,
    nullif(new.raw_user_meta_data ->> 'governorate_id', '')::smallint
  )
  on conflict (id) do nothing;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.is_current_user_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.is_admin();
$function$
;

CREATE OR REPLACE FUNCTION public.merchant_update_shop_order(p_order_id uuid, p_new_status text, p_merchant_note text DEFAULT NULL::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'يجب تسجيل الدخول.';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if not found or v_order.seller_id <> auth.uid() then
    raise exception 'الطلب غير موجود أو لا تملك صلاحية إدارته.';
  end if;

  if not (
    (v_order.status = 'pending' and p_new_status in ('accepted','rejected'))
    or (v_order.status = 'accepted' and p_new_status = 'preparing')
    or (v_order.status = 'preparing' and p_new_status = 'ready')
    or (v_order.status = 'ready' and p_new_status = 'completed')
  ) then
    raise exception 'لا يمكن الانتقال من حالة % إلى الحالة المطلوبة.', v_order.status;
  end if;

  if p_merchant_note is not null and char_length(p_merchant_note) > 1000 then
    raise exception 'ملاحظة التاجر أطول من الحد المسموح.';
  end if;

  update public.orders
  set status = p_new_status,
      merchant_note = case when p_merchant_note is null then merchant_note else nullif(btrim(p_merchant_note), '') end,
      updated_at = now(),
      status_updated_at = now()
  where id = p_order_id;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.place_shop_order(p_offer_id uuid, p_quantity integer DEFAULT 1, p_customer_name text DEFAULT NULL::text, p_customer_phone text DEFAULT NULL::text, p_customer_note text DEFAULT NULL::text)
 RETURNS TABLE(order_id uuid, order_code text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_buyer_id uuid := auth.uid();
  v_offer record;
  v_customer_name text := nullif(btrim(p_customer_name), '');
  v_customer_phone text := nullif(btrim(p_customer_phone), '');
  v_order_id uuid;
  v_order_code text;
begin
  if v_buyer_id is null then
    raise exception 'يجب تسجيل الدخول قبل إرسال الطلب.';
  end if;

  if not exists (
    select 1 from public.profiles p
    where p.id = v_buyer_id and p.account_type = 'customer'
  ) then
    raise exception 'هذه العملية متاحة لحسابات المستخدمين فقط.';
  end if;

  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'الكمية يجب أن تكون بين 1 و20.';
  end if;

  if v_customer_name is null or char_length(v_customer_name) < 2 or char_length(v_customer_name) > 120 then
    raise exception 'أدخل اسماً صحيحاً للتواصل.';
  end if;

  if v_customer_phone is null or char_length(v_customer_phone) < 5 or char_length(v_customer_phone) > 30 then
    raise exception 'أدخل رقم هاتف صحيحاً للتواصل.';
  end if;

  if p_customer_note is not null and char_length(p_customer_note) > 1000 then
    raise exception 'الملاحظة أطول من الحد المسموح.';
  end if;

  select
    sp.id as offer_id, sp.shop_id, sp.product_id, sp.variant_id, sp.price,
    sp.availability, sp.is_active, pr.name as product_name, pv.label as variant_label,
    s.owner_id as seller_id, s.status as shop_status, s.is_demo,
    pr.status as product_status, seller_profile.account_type as seller_account_type
  into v_offer
  from public.shop_products sp
  join public.shops s on s.id = sp.shop_id
  join public.products pr on pr.id = sp.product_id
  left join public.product_variants pv on pv.id = sp.variant_id
  left join public.profiles seller_profile on seller_profile.id = s.owner_id
  where sp.id = p_offer_id
  for update of sp;

  if not found then
    raise exception 'العرض الذي اخترته لم يعد موجوداً.';
  end if;

  if not v_offer.is_active
     or v_offer.availability = 'out_of_stock'
     or v_offer.shop_status <> 'active'
     or v_offer.is_demo
     or v_offer.product_status <> 'approved'
     or v_offer.seller_account_type <> 'merchant' then
    raise exception 'هذا العرض غير متاح للطلب حالياً.';
  end if;

  if v_offer.seller_id = v_buyer_id then
    raise exception 'لا يمكنك إرسال طلب إلى متجرك الخاص.';
  end if;

  insert into public.orders (
    buyer_id, seller_id, shop_id, customer_name, customer_phone,
    customer_note, total_usd
  )
  values (
    v_buyer_id, v_offer.seller_id, v_offer.shop_id, v_customer_name,
    v_customer_phone, nullif(btrim(p_customer_note), ''),
    round(v_offer.price * p_quantity, 2)
  )
  returning id, public.orders.order_code into v_order_id, v_order_code;

  insert into public.order_items (
    order_id, offer_id, product_id, variant_id, product_name,
    variant_label, quantity, unit_price_usd, line_total_usd
  )
  values (
    v_order_id, v_offer.offer_id, v_offer.product_id, v_offer.variant_id,
    v_offer.product_name, v_offer.variant_label, p_quantity,
    v_offer.price, round(v_offer.price * p_quantity, 2)
  );

  return query select v_order_id, v_order_code;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.prepare_subscription_payment_request()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_settings public.subscription_payment_settings%rowtype; v_price numeric(14,2);
begin
 if auth.uid() is null or new.owner_id is distinct from auth.uid() then raise exception 'not authorized'; end if;
 if not exists (select 1 from public.profiles p where p.id = auth.uid() and p.account_type = 'merchant') then raise exception 'هذه الخدمة مخصصة لحسابات التجار فقط.'; end if;
 if not exists (select 1 from public.shops s where s.id = new.root_shop_id and s.parent_shop_id is null and s.owner_id = auth.uid() and not s.is_demo and s.status = 'active') then raise exception 'المتجر الرئيسي غير موجود أو غير متاح لهذا الحساب.'; end if;
 select * into v_settings from public.subscription_payment_settings where id = 1;
 if not found then raise exception 'إعدادات الدفع غير مكتملة. تواصل مع الإدارة.'; end if;
 if new.plan_code = 'monthly' then v_price := v_settings.monthly_price_syp;
 elsif new.plan_code = 'yearly' then v_price := v_settings.yearly_price_syp;
 else raise exception 'نوع الاشتراك غير صالح.'; end if;
 if new.payment_method = 'shamcash' then
  if not v_settings.shamcash_enabled or nullif(btrim(v_settings.shamcash_wallet_number), '') is null or v_price is null or v_price <= 0 then raise exception 'الدفع عبر شام كاش غير متاح حالياً أو لم يحدد المدير السعر وبيانات المحفظة.'; end if;
  new.transaction_reference := nullif(btrim(new.transaction_reference), '');
  if new.transaction_reference is null or length(new.transaction_reference) > 120 then raise exception 'أدخل رقم عملية التحويل الصحيح.'; end if;
  new.status := 'pending_review';
 elsif new.payment_method = 'whatsapp' then
  if not v_settings.whatsapp_enabled or nullif(btrim(v_settings.whatsapp_number), '') is null then raise exception 'التواصل عبر واتساب غير متاح حالياً.'; end if;
  new.transaction_reference := null; new.status := 'pending_contact';
 else raise exception 'وسيلة الدفع غير صالحة.'; end if;
 new.amount_syp := v_price;
 new.wallet_number_snapshot := v_settings.shamcash_wallet_number;
 new.wallet_name_snapshot := v_settings.shamcash_account_name;
 new.whatsapp_number_snapshot := v_settings.whatsapp_number;
 new.instructions_snapshot := v_settings.transfer_instructions;
 new.admin_note := null; new.reviewed_by := null; new.reviewed_at := null; new.subscription_id := null;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.prevent_profile_account_type_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.account_type is distinct from old.account_type then
    raise exception 'account_type is immutable after registration';
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.protect_shop_fields()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_parent public.shops%rowtype; v_root_name text;
begin
 if tg_op='INSERT' then
  if new.location is null or new.governorate_id is null
     or nullif(btrim(new.city),'') is null
     or nullif(btrim(new.address),'') is null then
   raise exception 'A governorate, city, detailed address, and confirmed map location are required';
  end if;
  if new.parent_shop_id is null then
   new.root_shop_id:=new.id;
  else
   if not private.is_admin() then raise exception 'Branch shops can only be created by an administrator after approval'; end if;
   select * into v_parent from public.shops s where s.id=new.parent_shop_id for key share;
   if not found or v_parent.parent_shop_id is not null then raise exception 'A branch must reference an existing root shop'; end if;
   new.owner_id:=v_parent.owner_id; new.root_shop_id:=v_parent.id; new.name:=v_parent.name; new.is_demo:=v_parent.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=false; new.status:='active'; new.owner_id:=(select auth.uid());
  end if;
 else
  if old.parent_shop_id is null then
   new.parent_shop_id:=null; new.root_shop_id:=old.id;
  else
   if new.parent_shop_id is distinct from old.parent_shop_id or new.root_shop_id is distinct from old.root_shop_id then
    raise exception 'A branch cannot be moved to another root shop';
   end if;
   select s.name into v_root_name from public.shops s where s.id=old.root_shop_id;
   new.name:=v_root_name; new.owner_id:=old.owner_id; new.is_demo:=old.is_demo;
  end if;
  if (select auth.uid()) is not null and not private.is_admin() then
   new.is_verified:=old.is_verified; new.status:=old.status; new.owner_id:=old.owner_id;
  end if;
 end if;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.sync_branch_names_from_root()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
 if old.parent_shop_id is null and new.name is distinct from old.name then
  update public.shops set name=new.name where parent_shop_id=new.id;
 end if;
 return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.touch_shop_product()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_rate numeric;
  v_source text;
  v_captured_at timestamptz;
begin
  if new.entered_currency = 'SYP' then
    if new.entered_price is null or new.entered_price <= 0 then
      raise exception 'entered_price must be greater than zero';
    end if;

    if tg_op = 'UPDATE'
       and new.entered_price is not distinct from old.entered_price
       and new.entered_currency is not distinct from old.entered_currency then
      new.price := old.price;
      new.currency := old.currency;
      new.exchange_rate := old.exchange_rate;
      new.exchange_rate_source := old.exchange_rate_source;
      new.exchange_rate_at := old.exchange_rate_at;
    else
      select er.rate, er.source, er.captured_at
        into v_rate, v_source, v_captured_at
      from public.exchange_rates er
      where er.base_currency = 'USD'
        and er.quote_currency = 'SYP'
        and er.is_active = true
        and er.is_demo = false
      order by er.captured_at desc
      limit 1;

      if v_rate is null or v_rate <= 0 or v_source is null or v_captured_at is null then
        raise exception 'No active administrator-managed USD/SYP exchange rate is available';
      end if;

      new.price := round(new.entered_price / v_rate, 2);
      new.currency := 'USD';
      new.exchange_rate := v_rate;
      new.exchange_rate_source := v_source;
      new.exchange_rate_at := v_captured_at;
    end if;
  elsif new.entered_currency = 'USD' then
    if new.entered_price is null or new.entered_price <= 0 then
      raise exception 'entered_price must be greater than zero';
    end if;
    new.price := new.entered_price;
    new.currency := 'USD';
    new.exchange_rate := null;
    new.exchange_rate_source := null;
    new.exchange_rate_at := null;
  elsif new.entered_currency is null then
    if new.currency <> 'USD' or new.price is null or new.price <= 0 then
      raise exception 'Shop product prices must be positive USD values';
    end if;
    new.exchange_rate := null;
    new.exchange_rate_source := null;
    new.exchange_rate_at := null;
  else
    raise exception 'Unsupported entered currency';
  end if;

  new.updated_at := now();

  if tg_op = 'INSERT' then
    new.price_updated_at := now();
  elsif new.price is distinct from old.price
     or new.entered_price is distinct from old.entered_price
     or new.entered_currency is distinct from old.entered_currency then
    new.price_updated_at := now();
  end if;

  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin new.updated_at := now(); return new; end $function$
;

-- Public triggers
drop trigger if exists orders_require_active_shop_subscription on orders;
CREATE TRIGGER orders_require_active_shop_subscription BEFORE INSERT ON orders FOR EACH ROW EXECUTE FUNCTION enforce_order_shop_subscription();
drop trigger if exists products_touch on products;
CREATE TRIGGER products_touch BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
drop trigger if exists profiles_account_type_immutable on profiles;
CREATE TRIGGER profiles_account_type_immutable BEFORE UPDATE OF account_type ON profiles FOR EACH ROW EXECUTE FUNCTION prevent_profile_account_type_change();
drop trigger if exists shop_products_touch on shop_products;
CREATE TRIGGER shop_products_touch BEFORE INSERT OR UPDATE ON shop_products FOR EACH ROW EXECUTE FUNCTION touch_shop_product();
drop trigger if exists shops_issue_first_trial on shops;
CREATE TRIGGER shops_issue_first_trial AFTER INSERT ON shops FOR EACH ROW EXECUTE FUNCTION private.issue_first_merchant_trial();
drop trigger if exists shops_protect on shops;
CREATE TRIGGER shops_protect BEFORE INSERT OR UPDATE ON shops FOR EACH ROW EXECUTE FUNCTION protect_shop_fields();
drop trigger if exists shops_sync_branch_names on shops;
CREATE TRIGGER shops_sync_branch_names AFTER UPDATE OF name ON shops FOR EACH ROW EXECUTE FUNCTION sync_branch_names_from_root();
drop trigger if exists shops_touch on shops;
CREATE TRIGGER shops_touch BEFORE UPDATE ON shops FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
drop trigger if exists subscription_payment_requests_prepare on subscription_payment_requests;
CREATE TRIGGER subscription_payment_requests_prepare BEFORE INSERT ON subscription_payment_requests FOR EACH ROW EXECUTE FUNCTION prepare_subscription_payment_request();

-- Auth user triggers
drop trigger if exists on_auth_user_created on auth.users;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
drop trigger if exists on_auth_user_created_profile on auth.users;
CREATE TRIGGER on_auth_user_created_profile AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Enable RLS
alter table public.accessory_compatibility enable row level security;
alter table public.admins enable row level security;
alter table public.brands enable row level security;
alter table public.categories enable row level security;
alter table public.exchange_rates enable row level security;
alter table public.governorates enable row level security;
alter table public.merchant_trial_claims enable row level security;
alter table public.mobile_operators enable row level security;
alter table public.operator_services enable row level security;
alter table public.order_items enable row level security;
alter table public.orders enable row level security;
alter table public.product_requests enable row level security;
alter table public.product_variants enable row level security;
alter table public.products enable row level security;
alter table public.profiles enable row level security;
alter table public.shop_branch_requests enable row level security;
alter table public.shop_contacts enable row level security;
alter table public.shop_products enable row level security;
alter table public.shop_subscriptions enable row level security;
alter table public.shops enable row level security;
alter table public.subscription_payment_requests enable row level security;
alter table public.subscription_payment_settings enable row level security;
alter table public.syrian_admin_areas enable row level security;

-- Policies
drop policy if exists "admin delete" on public.accessory_compatibility;
create policy "admin delete" on public.accessory_compatibility as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "admin insert" on public.accessory_compatibility;
create policy "admin insert" on public.accessory_compatibility as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "admin update" on public.accessory_compatibility;
create policy "admin update" on public.accessory_compatibility as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "public read" on public.accessory_compatibility;
create policy "public read" on public.accessory_compatibility as PERMISSIVE for SELECT to anon, authenticated using (true);

drop policy if exists "admin delete" on public.brands;
create policy "admin delete" on public.brands as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "admin insert" on public.brands;
create policy "admin insert" on public.brands as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "admin update" on public.brands;
create policy "admin update" on public.brands as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "public read" on public.brands;
create policy "public read" on public.brands as PERMISSIVE for SELECT to anon, authenticated using (true);

drop policy if exists "admin delete" on public.categories;
create policy "admin delete" on public.categories as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "admin insert" on public.categories;
create policy "admin insert" on public.categories as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "admin update" on public.categories;
create policy "admin update" on public.categories as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "public read" on public.categories;
create policy "public read" on public.categories as PERMISSIVE for SELECT to anon, authenticated using (true);

drop policy if exists "exchange rates admin delete" on public.exchange_rates;
create policy "exchange rates admin delete" on public.exchange_rates as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "exchange rates admin insert" on public.exchange_rates;
create policy "exchange rates admin insert" on public.exchange_rates as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "exchange rates admin update" on public.exchange_rates;
create policy "exchange rates admin update" on public.exchange_rates as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "exchange rates public read" on public.exchange_rates;
create policy "exchange rates public read" on public.exchange_rates as PERMISSIVE for SELECT to anon, authenticated using (((is_active AND (NOT is_demo)) OR private.is_admin()));

drop policy if exists "admin delete" on public.governorates;
create policy "admin delete" on public.governorates as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "admin insert" on public.governorates;
create policy "admin insert" on public.governorates as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "admin update" on public.governorates;
create policy "admin update" on public.governorates as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "public read" on public.governorates;
create policy "public read" on public.governorates as PERMISSIVE for SELECT to anon, authenticated using (true);

drop policy if exists merchant_trial_claims_read on public.merchant_trial_claims;
create policy merchant_trial_claims_read on public.merchant_trial_claims as PERMISSIVE for SELECT to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "operators admin delete" on public.mobile_operators;
create policy "operators admin delete" on public.mobile_operators as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "operators admin insert" on public.mobile_operators;
create policy "operators admin insert" on public.mobile_operators as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "operators admin update" on public.mobile_operators;
create policy "operators admin update" on public.mobile_operators as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "operators public read" on public.mobile_operators;
create policy "operators public read" on public.mobile_operators as PERMISSIVE for SELECT to anon, authenticated using (((is_active AND (NOT is_demo)) OR private.is_admin()));

drop policy if exists "operator services admin delete" on public.operator_services;
create policy "operator services admin delete" on public.operator_services as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "operator services admin insert" on public.operator_services;
create policy "operator services admin insert" on public.operator_services as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "operator services admin update" on public.operator_services;
create policy "operator services admin update" on public.operator_services as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "operator services public read" on public.operator_services;
create policy "operator services public read" on public.operator_services as PERMISSIVE for SELECT to anon, authenticated using (((is_published AND (NOT is_demo) AND (EXISTS ( SELECT 1
   FROM mobile_operators o
  WHERE ((o.id = operator_services.operator_id) AND o.is_active AND (NOT o.is_demo))))) OR private.is_admin()));

drop policy if exists order_items_select_participants on public.order_items;
create policy order_items_select_participants on public.order_items as PERMISSIVE for SELECT to authenticated using ((EXISTS ( SELECT 1
   FROM orders o
  WHERE ((o.id = order_items.order_id) AND ((( SELECT auth.uid() AS uid) = o.buyer_id) OR (( SELECT auth.uid() AS uid) = o.seller_id) OR ( SELECT private.is_admin() AS is_admin))))));

drop policy if exists orders_select_participants on public.orders;
create policy orders_select_participants on public.orders as PERMISSIVE for SELECT to authenticated using (((( SELECT auth.uid() AS uid) = buyer_id) OR (( SELECT auth.uid() AS uid) = seller_id) OR ( SELECT private.is_admin() AS is_admin)));

drop policy if exists "requests admin update" on public.product_requests;
create policy "requests admin update" on public.product_requests as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "requests delete" on public.product_requests;
create policy "requests delete" on public.product_requests as PERMISSIVE for DELETE to authenticated using ((private.is_admin() OR ((requested_by = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::request_status))));

drop policy if exists "requests insert" on public.product_requests;
create policy "requests insert" on public.product_requests as PERMISSIVE for INSERT to authenticated with check (((requested_by = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::request_status) AND (product_id IS NULL) AND (admin_note IS NULL) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.account_type = 'merchant'::text))))));

drop policy if exists "requests read" on public.product_requests;
create policy "requests read" on public.product_requests as PERMISSIVE for SELECT to authenticated using (((requested_by = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "admin delete" on public.product_variants;
create policy "admin delete" on public.product_variants as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "admin insert" on public.product_variants;
create policy "admin insert" on public.product_variants as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "admin update" on public.product_variants;
create policy "admin update" on public.product_variants as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "public read" on public.product_variants;
create policy "public read" on public.product_variants as PERMISSIVE for SELECT to anon, authenticated using (true);

drop policy if exists "products admin delete" on public.products;
create policy "products admin delete" on public.products as PERMISSIVE for DELETE to authenticated using (private.is_admin());

drop policy if exists "products admin insert" on public.products;
create policy "products admin insert" on public.products as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists "products admin update" on public.products;
create policy "products admin update" on public.products as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists "products read" on public.products;
create policy "products read" on public.products as PERMISSIVE for SELECT to anon, authenticated using (((status = 'approved'::product_status) OR (created_by = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "own profile read" on public.profiles;
create policy "own profile read" on public.profiles as PERMISSIVE for SELECT to authenticated using ((id = ( SELECT auth.uid() AS uid)));

drop policy if exists "own profile update" on public.profiles;
create policy "own profile update" on public.profiles as PERMISSIVE for UPDATE to authenticated using ((id = ( SELECT auth.uid() AS uid))) with check ((id = ( SELECT auth.uid() AS uid)));

drop policy if exists shop_branch_requests_admin_update on public.shop_branch_requests;
create policy shop_branch_requests_admin_update on public.shop_branch_requests as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists shop_branch_requests_insert on public.shop_branch_requests;
create policy shop_branch_requests_insert on public.shop_branch_requests as PERMISSIVE for INSERT to authenticated with check (((owner_id = ( SELECT auth.uid() AS uid)) AND (status = 'pending'::text) AND (reviewed_by IS NULL) AND (reviewed_at IS NULL) AND (created_shop_id IS NULL) AND (EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = s.root_shop_id) AND (s.parent_shop_id IS NULL) AND (s.owner_id = ( SELECT auth.uid() AS uid)) AND (NOT s.is_demo) AND (s.status = 'active'::shop_status)))) AND private.shop_has_active_subscription(root_shop_id)));

drop policy if exists shop_branch_requests_read on public.shop_branch_requests;
create policy shop_branch_requests_read on public.shop_branch_requests as PERMISSIVE for SELECT to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "contacts delete" on public.shop_contacts;
create policy "contacts delete" on public.shop_contacts as PERMISSIVE for DELETE to authenticated using ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_contacts.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists "contacts read" on public.shop_contacts;
create policy "contacts read" on public.shop_contacts as PERMISSIVE for SELECT to anon, authenticated using ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_contacts.shop_id) AND (((s.status = 'active'::shop_status) AND (NOT s.is_demo) AND private.shop_has_active_subscription(s.root_shop_id)) OR (s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists "contacts update" on public.shop_contacts;
create policy "contacts update" on public.shop_contacts as PERMISSIVE for UPDATE to authenticated using ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_contacts.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()))))) with check ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_contacts.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists "contacts write" on public.shop_contacts;
create policy "contacts write" on public.shop_contacts as PERMISSIVE for INSERT to authenticated with check ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_contacts.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists "offers delete" on public.shop_products;
create policy "offers delete" on public.shop_products as PERMISSIVE for DELETE to authenticated using ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists "offers insert" on public.shop_products;
create policy "offers insert" on public.shop_products as PERMISSIVE for INSERT to authenticated with check ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND (s.owner_id = ( SELECT auth.uid() AS uid))))));

drop policy if exists "offers read" on public.shop_products;
create policy "offers read" on public.shop_products as PERMISSIVE for SELECT to anon, authenticated using (((is_active AND (EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND (s.status = 'active'::shop_status) AND (NOT s.is_demo) AND private.shop_has_active_subscription(s.root_shop_id))))) OR (EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()))))));

drop policy if exists "offers update" on public.shop_products;
create policy "offers update" on public.shop_products as PERMISSIVE for UPDATE to authenticated using ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()))))) with check ((EXISTS ( SELECT 1
   FROM shops s
  WHERE ((s.id = shop_products.shop_id) AND ((s.owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())))));

drop policy if exists shop_subscriptions_admin_insert on public.shop_subscriptions;
create policy shop_subscriptions_admin_insert on public.shop_subscriptions as PERMISSIVE for INSERT to authenticated with check (private.is_admin());

drop policy if exists shop_subscriptions_admin_update on public.shop_subscriptions;
create policy shop_subscriptions_admin_update on public.shop_subscriptions as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists shop_subscriptions_read on public.shop_subscriptions;
create policy shop_subscriptions_read on public.shop_subscriptions as PERMISSIVE for SELECT to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "shops delete" on public.shops;
create policy "shops delete" on public.shops as PERMISSIVE for DELETE to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "shops insert" on public.shops;
create policy "shops insert" on public.shops as PERMISSIVE for INSERT to authenticated with check ((((owner_id = ( SELECT auth.uid() AS uid)) AND (parent_shop_id IS NULL) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.account_type = 'merchant'::text))))) OR private.is_admin()));

drop policy if exists "shops read" on public.shops;
create policy "shops read" on public.shops as PERMISSIVE for SELECT to anon, authenticated using ((((status = 'active'::shop_status) AND (NOT is_demo) AND private.shop_has_active_subscription(root_shop_id)) OR (owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists "shops update" on public.shops;
create policy "shops update" on public.shops as PERMISSIVE for UPDATE to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin())) with check (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists subscription_payment_requests_admin_update on public.subscription_payment_requests;
create policy subscription_payment_requests_admin_update on public.subscription_payment_requests as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists subscription_payment_requests_insert on public.subscription_payment_requests;
create policy subscription_payment_requests_insert on public.subscription_payment_requests as PERMISSIVE for INSERT to authenticated with check (((owner_id = ( SELECT auth.uid() AS uid)) AND (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.account_type = 'merchant'::text))))));

drop policy if exists subscription_payment_requests_read on public.subscription_payment_requests;
create policy subscription_payment_requests_read on public.subscription_payment_requests as PERMISSIVE for SELECT to authenticated using (((owner_id = ( SELECT auth.uid() AS uid)) OR private.is_admin()));

drop policy if exists subscription_payment_settings_admin_update on public.subscription_payment_settings;
create policy subscription_payment_settings_admin_update on public.subscription_payment_settings as PERMISSIVE for UPDATE to authenticated using (private.is_admin()) with check (private.is_admin());

drop policy if exists subscription_payment_settings_read on public.subscription_payment_settings;
create policy subscription_payment_settings_read on public.subscription_payment_settings as PERMISSIVE for SELECT to authenticated using ((private.is_admin() OR (EXISTS ( SELECT 1
   FROM profiles p
  WHERE ((p.id = ( SELECT auth.uid() AS uid)) AND (p.account_type = 'merchant'::text))))));

drop policy if exists "public read Syrian admin areas" on public.syrian_admin_areas;
create policy "public read Syrian admin areas" on public.syrian_admin_areas as PERMISSIVE for SELECT to anon, authenticated using (true);

-- Table grants
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.accessory_compatibility to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.accessory_compatibility to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.accessory_compatibility to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.admins to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.brands to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.brands to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.brands to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.categories to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.categories to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.categories to service_role;
grant SELECT on table public.exchange_rates to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.exchange_rates to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.exchange_rates to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.governorates to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.governorates to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.governorates to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.merchant_trial_claims to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.merchant_trial_claims to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.merchant_trial_claims to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.mobile_operators to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.mobile_operators to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.mobile_operators to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.operator_services to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.operator_services to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.operator_services to service_role;
grant SELECT on table public.order_items to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.order_items to service_role;
grant SELECT on table public.orders to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.orders to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_requests to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_requests to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_requests to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_variants to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_variants to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.product_variants to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.products to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.products to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.products to service_role;
grant SELECT on table public.profiles to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.profiles to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_branch_requests to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_branch_requests to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_branch_requests to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_contacts to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_contacts to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_contacts to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_products to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_products to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_products to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_subscriptions to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_subscriptions to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shop_subscriptions to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shops to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shops to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.shops to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_requests to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_requests to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_requests to service_role;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_settings to anon;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_settings to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.subscription_payment_settings to service_role;
grant SELECT on table public.syrian_admin_areas to anon;
grant SELECT on table public.syrian_admin_areas to authenticated;
grant DELETE, INSERT, REFERENCES, SELECT, TRIGGER, TRUNCATE, UPDATE on table public.syrian_admin_areas to service_role;

-- Column comments
comment on column public.profiles.preferred_latitude is 'Saved customer search location latitude; approximate when selected from administrative directory.';
comment on column public.profiles.preferred_longitude is 'Saved customer search location longitude; approximate when selected from administrative directory.';
comment on column public.shops.city is 'City or locality used for shop discovery and address display.';
comment on column public.shops.area is 'Neighborhood or subdistrict used for shop discovery and address display.';
comment on column public.shop_products.price is 'Canonical stored price in USD.';
comment on column public.shop_products.currency is 'Fixed currency marker; must always be USD.';
comment on column public.shop_products.entered_price is 'Original amount entered by the merchant, before conversion.';
comment on column public.shop_products.entered_currency is 'Original merchant input currency (USD or SYP); canonical price remains USD.';
comment on column public.shop_products.exchange_rate is 'SYP per 1 USD used when converting an SYP input to USD.';
comment on column public.shop_products.exchange_rate_source is 'Source/name of the exchange rate used for the conversion.';
comment on column public.shop_products.exchange_rate_at is 'Timestamp of the exchange rate used for the conversion.';


-- Schema usage and function execution privileges, matching the live database.
grant usage on schema public to anon, authenticated, service_role;
grant usage on schema private to anon, authenticated;
grant usage on schema extensions to anon, authenticated, service_role;

-- Remove default PUBLIC execution then grant only to roles that can execute each function.
grant execute on function admin_activate_shop_subscription(uuid,text,text) to authenticated;
grant execute on function admin_activate_shop_subscription(uuid,text,text) to service_role;
grant execute on function admin_list_merchants() to authenticated;
grant execute on function admin_list_merchants() to service_role;
grant execute on function admin_review_product_request(uuid,text,integer,text) to authenticated;
grant execute on function admin_review_product_request(uuid,text,integer,text) to service_role;
grant execute on function admin_review_shop_branch_request(uuid,text,text) to authenticated;
grant execute on function admin_review_shop_branch_request(uuid,text,text) to service_role;
grant execute on function admin_review_subscription_payment_request(uuid,text,text) to authenticated;
grant execute on function admin_review_subscription_payment_request(uuid,text,text) to service_role;
grant execute on function admin_set_usd_syp_rate(numeric,text,timestamp with time zone) to authenticated;
grant execute on function admin_set_usd_syp_rate(numeric,text,timestamp with time zone) to service_role;
grant execute on function customer_cancel_shop_order(uuid) to authenticated;
grant execute on function customer_cancel_shop_order(uuid) to service_role;
grant execute on function enforce_order_shop_subscription() to service_role;
grant execute on function get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,item_condition,boolean,text,integer,integer) to anon;
grant execute on function get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,item_condition,boolean,text,integer,integer) to authenticated;
grant execute on function get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,item_condition,boolean,text,integer,integer) to service_role;
grant execute on function get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) to anon;
grant execute on function get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) to authenticated;
grant execute on function get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) to service_role;
grant execute on function get_public_shop_directory(double precision,double precision) to anon;
grant execute on function get_public_shop_directory(double precision,double precision) to authenticated;
grant execute on function get_public_shop_directory(double precision,double precision) to service_role;
grant execute on function handle_new_user() to service_role;
grant execute on function is_current_user_admin() to authenticated;
grant execute on function is_current_user_admin() to service_role;
grant execute on function merchant_update_shop_order(uuid,text,text) to authenticated;
grant execute on function merchant_update_shop_order(uuid,text,text) to service_role;
grant execute on function place_shop_order(uuid,integer,text,text,text) to authenticated;
grant execute on function place_shop_order(uuid,integer,text,text,text) to service_role;
grant execute on function prepare_subscription_payment_request() to service_role;
grant execute on function prevent_profile_account_type_change() to anon;
grant execute on function prevent_profile_account_type_change() to authenticated;
grant execute on function prevent_profile_account_type_change() to service_role;
grant execute on function private.is_admin() to anon;
grant execute on function private.is_admin() to authenticated;
grant execute on function private.shop_has_active_subscription(uuid) to anon;
grant execute on function private.shop_has_active_subscription(uuid) to authenticated;
grant execute on function protect_shop_fields() to anon;
grant execute on function protect_shop_fields() to authenticated;
grant execute on function protect_shop_fields() to service_role;
grant execute on function sync_branch_names_from_root() to anon;
grant execute on function sync_branch_names_from_root() to authenticated;
grant execute on function sync_branch_names_from_root() to service_role;
grant execute on function touch_shop_product() to anon;
grant execute on function touch_shop_product() to authenticated;
grant execute on function touch_shop_product() to service_role;
grant execute on function touch_updated_at() to anon;
grant execute on function touch_updated_at() to authenticated;
grant execute on function touch_updated_at() to service_role;
revoke all on function admin_activate_shop_subscription(uuid,text,text) from public;
revoke all on function admin_list_merchants() from public;
revoke all on function admin_review_product_request(uuid,text,integer,text) from public;
revoke all on function admin_review_shop_branch_request(uuid,text,text) from public;
revoke all on function admin_review_subscription_payment_request(uuid,text,text) from public;
revoke all on function admin_set_usd_syp_rate(numeric,text,timestamp with time zone) from public;
revoke all on function customer_cancel_shop_order(uuid) from public;
revoke all on function enforce_order_shop_subscription() from public;
revoke all on function get_nearby_offers(uuid,double precision,double precision,numeric,numeric,numeric,text,item_condition,boolean,text,integer,integer) from public;
revoke all on function get_nearby_products(double precision,double precision,numeric,integer,integer,text,integer,integer) from public;
revoke all on function get_public_shop_directory(double precision,double precision) from public;
revoke all on function handle_new_user() from public;
revoke all on function is_current_user_admin() from public;
revoke all on function merchant_update_shop_order(uuid,text,text) from public;
revoke all on function place_shop_order(uuid,integer,text,text,text) from public;
revoke all on function prepare_subscription_payment_request() from public;
revoke all on function prevent_profile_account_type_change() from public;
revoke all on function private.is_admin() from public;
revoke all on function private.issue_first_merchant_trial() from public;
revoke all on function private.shop_has_active_subscription(uuid) from public;
revoke all on function protect_shop_fields() from public;
revoke all on function sync_branch_names_from_root() from public;
revoke all on function touch_shop_product() from public;
revoke all on function touch_updated_at() from public;


-- Storage bucket and policies, retained from the previously applied migration.
-- Public read access for product images; writes are restricted to administrators.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'product-images',
  'product-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
set name = excluded.name,
    public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Admins can delete product images" on storage.objects;
create policy "Admins can delete product images"
on storage.objects for delete to authenticated
using (bucket_id = 'product-images' and private.is_admin());

drop policy if exists "Admins can update product images" on storage.objects;
create policy "Admins can update product images"
on storage.objects for update to authenticated
using (bucket_id = 'product-images' and private.is_admin())
with check (bucket_id = 'product-images' and private.is_admin());

drop policy if exists "Admins can upload product images" on storage.objects;
create policy "Admins can upload product images"
on storage.objects for insert to authenticated
with check (bucket_id = 'product-images' and private.is_admin());

drop policy if exists "Public can view product images" on storage.objects;
create policy "Public can view product images"
on storage.objects for select to public
using (bucket_id = 'product-images');
