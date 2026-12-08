# سجل تغييرات قاعدة البيانات

## سياسة التسعير

جدول `public.shop_products` يحتفظ بالسعر النهائي بالدولار الأمريكي حصراً. الحقول الإضافية:
- `entered_price`
- `entered_currency`
- `exchange_rate`
- `exchange_rate_source`
- `exchange_rate_at`

Trigger `touch_shop_product()` يحول SYP إلى USD باستخدام سعر نشط وغير تجريبي من `public.exchange_rates` على الخادم. لا يعتمد على سعر صرف يرسله المتصفح. عند عدم وجود سعر إداري حقيقي، يرفض إدخال SYP عمداً.

لا يوجد حالياً سعر صرف USD/SYP حقيقي نشط؛ لا تستخدم بيانات التجربة.

## حماية الصلاحيات

- نقل التحقق الإداري إلى `private.is_admin()` في مخطط غير مكشوف عبر Data API.
- تعديل سياسات RLS لاستخدام دالة التحقق الداخلية.
- منع المستخدم من تغيير `profiles.account_type` بعد التسجيل.
- فصل صلاحية المدير عن نوع الحساب.
- RPCs الإدارية تتحقق داخلياً من `private.is_admin()`.
- RPCs الطلبات تتحقق من `auth.uid()` وملكية الطلب أو العرض.

## المتاجر والفروع والاشتراكات

- دعم المدينة والمنطقة في `shops`.
- دعم المتجر الرئيسي والفروع باستخدام `parent_shop_id` و`root_shop_id`.
- دعم الاشتراكات والتجربة المجانية وطلبات الدفع اليدوي.
- تقييد ظهور المتجر وعروضه بحالة الاشتراك.

## البحث العام والجغرافي

- RPCs `get_nearby_products`, `get_nearby_offers`, `get_public_shop_directory`.
- عند عدم إرسال نصف قطر، يمكن البحث عبر جميع المتاجر العامة المؤهلة.
- يستخدم PostGIS لحساب المسافة عند توفر إحداثيات المستخدم والمتجر.

## مخزن صور المنتجات

- Bucket: `product-images`.
- عام للقراءة.
- حد الملف: 5 MiB.
- أنواع الملفات: JPEG وPNG وWebP.
- الرفع والتعديل والحذف محصورة بالمدير عبر `private.is_admin()`.
- لم تُرفع صور فعلية بعد.

## تغييرات 8 ديسمبر 2026

### فهارس مفاتيح أجنبية ناقصة

أضيفت الفهارس التالية لتسريع الربط والعمليات المرتبطة بمفاتيح أجنبية:

- `order_items_offer_id_idx` على `order_items(offer_id)`
- `order_items_product_id_idx` على `order_items(product_id)`
- `order_items_variant_id_idx` على `order_items(variant_id)`
- `orders_shop_id_idx` على `orders(shop_id)`
- `shop_products_variant_product_idx` على `shop_products(variant_id, product_id)`

Migration: `20261208160232_add_missing_foreign_key_indexes`.

### توثيق حقول المدينة والمنطقة

تم تسجيل وجود `shops.city` و`shops.area` بترحيل idempotent بعد اكتشاف أن الأعمدة موجودة فعلياً لكن سجل الترحيلات لم يكن يعكس وجود ملف مطابق.

Migration: `20261208160237_add_shop_city_area_fields_reconciled`.

### اختبار تحويل SYP إلى USD

أُجري اختبار داخل معاملة تنتهي بـ ROLLBACK: إدخال 150,000 SYP مع سعر صرف اختباري 15,000 SYP لكل USD أنتج 10.00 USD، مع بقاء العملة النهائية USD وتسجيل سعر التحويل. تم التراجع عن المعاملة بالكامل؛ لم يُترك سعر صرف أو عرض اختباري جديد في قاعدة البيانات.

## مشكلة الترحيلات التاريخية

سجل Supabase يحتوي على 24 migration مطبقة، لكن ثمانية ملفات SQL تاريخية غير موجودة في GitHub. جرى توحيد أسماء الملفات الـ13 المتاحة مع الإصدارات المسجلة، وإضافة ملف مخزن الصور وملفي تغييرات 8 ديسمبر.

الإصدارات التاريخية المفقودة:
- `20261204225631_jawwal_syria_core_schema`
- `20261205005205_enforce_usd_shop_pricing_and_restrict_admin_rpc`
- `20261205005218_convert_merchant_prices_to_usd_before_save`
- `20261205005237_add_operator_content_and_exchange_rate_catalog`
- `20261205005320_move_admin_helper_out_of_exposed_schema`
- `20261205005911_seed_demo_accounts_shops_offers_and_requests`
- `20261205010040_hide_demo_shops_from_public_catalog`
- `20261205010937_add_account_preferences_and_profile_signup_trigger`

سجل Supabase لا يحتفظ بنص SQL الأصلي، ولم يُعثر على النص في سجل GitHub أو السياق السابق للمشروع. لا تُنشأ ملفات بديلة تخمينية ولا تُنفذ إعادة ضبط لقاعدة الإنتاج. يجب استعادة النص الأصلي أو بناء baseline كامل ومختبر على قاعدة منفصلة قبل اعتبار قابلية إعادة البناء مكتملة.
