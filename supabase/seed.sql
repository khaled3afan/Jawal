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


-- Requires the two Supabase Auth demo users to exist first:
-- merchant: 158fec4d-5c5d-447f-889a-f658c3af86c1
-- customer: 38b0bbe1-b466-45e0-8d35-87797c31625f
-- All contact values, addresses, products prices and requests below are placeholders.

UPDATE public.profiles SET display_name = CASE
 WHEN id='158fec4d-5c5d-447f-889a-f658c3af86c1' THEN 'التاجر التجريبي'
 WHEN id='38b0bbe1-b466-45e0-8d35-87797c31625f' THEN 'المستخدم التجريبي'
 ELSE display_name END
WHERE id IN ('158fec4d-5c5d-447f-889a-f658c3af86c1','38b0bbe1-b466-45e0-8d35-87797c31625f');

INSERT INTO public.shops (id,owner_id,name,description,governorate_id,address,opening_hours,is_demo) VALUES
('50000000-0000-4000-8000-000000000001','158fec4d-5c5d-447f-889a-f658c3af86c1','متجر جوال سوريا التجريبي - حلب','فرع تجريبي. جميع البيانات افتراضية.',3,'حلب - عنوان تجريبي غير حقيقي','{"sunday":"09:00-20:00","monday":"09:00-20:00","tuesday":"09:00-20:00","wednesday":"09:00-20:00","thursday":"09:00-20:00","friday":"closed","saturday":"09:00-20:00"}'::jsonb,true),
('50000000-0000-4000-8000-000000000002','158fec4d-5c5d-447f-889a-f658c3af86c1','متجر جوال سوريا التجريبي - دمشق','فرع تجريبي. العنوان والأسعار غير حقيقية.',1,'دمشق - عنوان تجريبي غير حقيقي','{"sunday":"10:00-19:00","monday":"10:00-19:00","tuesday":"10:00-19:00","wednesday":"10:00-19:00","thursday":"10:00-19:00","friday":"closed","saturday":"10:00-19:00"}'::jsonb,true),
('50000000-0000-4000-8000-000000000003','158fec4d-5c5d-447f-889a-f658c3af86c1','متجر جوال سوريا التجريبي - حمص','فرع تجريبي. البيانات افتراضية.',4,'حمص - عنوان تجريبي غير حقيقي','{"sunday":"09:00-18:00","monday":"09:00-18:00","tuesday":"09:00-18:00","wednesday":"09:00-18:00","thursday":"09:00-18:00","friday":"closed","saturday":"09:00-18:00"}'::jsonb,true)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.shop_contacts (id,shop_id,type,value,is_primary) VALUES
('51000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','phone','0000000000',true),
('51000000-0000-4000-8000-000000000002','50000000-0000-4000-8000-000000000001','whatsapp','0000000000',false),
('51000000-0000-4000-8000-000000000003','50000000-0000-4000-8000-000000000002','phone','0000000000',true),
('51000000-0000-4000-8000-000000000004','50000000-0000-4000-8000-000000000003','phone','0000000000',true)
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.shop_products
(id,shop_id,product_id,variant_id,price,currency,condition,availability,note,is_active,entered_price,entered_currency)
VALUES
('52000000-0000-4000-8000-000000000001','50000000-0000-4000-8000-000000000001','2f0bccfb-821a-4c44-8f91-5699f2f4772b','10000000-0000-4000-8000-000000000001',1,'USD','new','in_stock','سعر تجريبي فقط - ليس عرضاً حقيقياً',true,145,'USD'),
('52000000-0000-4000-8000-000000000002','50000000-0000-4000-8000-000000000001','e9877c7e-fe12-4e48-be22-df19e3f9b9ef','10000000-0000-4000-8000-000000000004',1,'USD','new','in_stock','سعر تجريبي فقط - ليس عرضاً حقيقياً',true,210,'USD'),
('52000000-0000-4000-8000-000000000003','50000000-0000-4000-8000-000000000002','97266e30-853d-476b-b4a3-30c7032c4954','10000000-0000-4000-8000-000000000005',1,'USD','new','low_stock','سعر تجريبي فقط - ليس عرضاً حقيقياً',true,165,'USD'),
('52000000-0000-4000-8000-000000000004','50000000-0000-4000-8000-000000000003','7b8f1c6e-ceaf-48db-9eca-191f5edff55f',NULL,1,'USD','new','in_stock','سعر تجريبي فقط - ليس عرضاً حقيقياً',true,18,'USD'),
('52000000-0000-4000-8000-000000000005','50000000-0000-4000-8000-000000000003','c6f9a29d-084f-41d0-bf91-4360eb0d7439',NULL,1,'USD','new','in_stock','سعر تجريبي فقط - ليس عرضاً حقيقياً',true,42,'USD')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.product_requests
(id,requested_by,shop_id,category_id,brand_name,product_name,details,status,admin_note) VALUES
('53000000-0000-4000-8000-000000000001','38b0bbe1-b466-45e0-8d35-87797c31625f',NULL,1,'Samsung','Galaxy A56 5G - طلب تجريبي','طلب وهمي لاختبار سير مراجعة المنتجات.','pending',NULL),
('53000000-0000-4000-8000-000000000002','158fec4d-5c5d-447f-889a-f658c3af86c1','50000000-0000-4000-8000-000000000001',6,'Ugreen','Ugreen Nexode 100W - طلب تجريبي','طلب افتراضي من حساب التاجر لاختبار ربط الطلب بالمتجر.','pending',NULL)
ON CONFLICT (id) DO NOTHING;
