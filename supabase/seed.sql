-- Demo seed data for Jawal Syria.
-- All rows in this file are explicitly marked as demo data or are catalogue fixtures.
-- This file is idempotent and must never contain real merchant prices or live operator codes.

INSERT INTO public.product_variants
  (id, product_id, label, storage_gb, ram_gb, color)
VALUES
  ('10000000-0000-4000-8000-000000000001','2f0bccfb-821a-4c44-8f91-5699f2f4772b','128GB / 6GB - Black',128,6,'أسود'),
  ('10000000-0000-4000-8000-000000000002','2f0bccfb-821a-4c44-8f91-5699f2f4772b','128GB / 6GB - Blue',128,6,'أزرق'),
  ('10000000-0000-4000-8000-000000000003','2f0bccfb-821a-4c44-8f91-5699f2f4772b','256GB / 8GB - Black',256,8,'أسود'),
  ('10000000-0000-4000-8000-000000000004','e9877c7e-fe12-4e48-be22-df19e3f9b9ef','256GB / 8GB - Titanium',256,8,'تيتانيوم'),
  ('10000000-0000-4000-8000-000000000005','97266e30-853d-476b-b4a3-30c7032c4954','256GB / 8GB - Midnight Black',256,8,'أسود')
ON CONFLICT (product_id,label) DO UPDATE SET
  storage_gb=EXCLUDED.storage_gb,
  ram_gb=EXCLUDED.ram_gb,
  color=EXCLUDED.color;

INSERT INTO public.accessory_compatibility (accessory_id,phone_id)
VALUES
  ('7b8f1c6e-ceaf-48db-9eca-191f5edff55f','2f0bccfb-821a-4c44-8f91-5699f2f4772b'),
  ('7b8f1c6e-ceaf-48db-9eca-191f5edff55f','e9877c7e-fe12-4e48-be22-df19e3f9b9ef')
ON CONFLICT (accessory_id,phone_id) DO NOTHING;

INSERT INTO public.mobile_operators (id,name,slug,is_active,is_demo)
VALUES
 ('20000000-0000-4000-8000-000000000001','سيريتل - بيانات تجريبية','syriatel-demo',true,true),
 ('20000000-0000-4000-8000-000000000002','MTN سوريا - بيانات تجريبية','mtn-syria-demo',true,true)
ON CONFLICT (slug) DO NOTHING;

INSERT INTO public.operator_services
 (id,operator_id,title,service_type,description,activation_code,validity,is_published,is_demo)
VALUES
 ('30000000-0000-4000-8000-000000000001','20000000-0000-4000-8000-000000000001','مثال تجريبي لباقة بيانات','package','بيانات وهمية للاختبار فقط وليست عرضاً حقيقياً.','*000#','غير محدد - مثال فقط',false,true),
 ('30000000-0000-4000-8000-000000000002','20000000-0000-4000-8000-000000000002','مثال تجريبي لكود خدمة','activation_code','كود افتراضي لا تستخدمه؛ أُضيف لاختبار الواجهة فقط.','*111#','غير محدد - مثال فقط',false,true)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.exchange_rates
 (id,base_currency,quote_currency,rate,source,captured_at,is_active,is_demo)
VALUES
 ('40000000-0000-4000-8000-000000000001','USD','SYP',15000,'DEMO ONLY - NOT A REAL EXCHANGE RATE',now(),false,true)
ON CONFLICT (id) DO NOTHING;
