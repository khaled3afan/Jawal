# عقد واجهات Supabase لتطبيق جوال سوريا

آخر مراجعة: 11 ديسمبر 2026  
المصدر المرجعي: مخطط Supabase الحي و`supabase/database.types.ts`.

هذا المستند يحدد الواجهات الموجودة حالياً التي يمكن لتطبيق Flutter استهلاكها. لا يعني إدراج الواجهة أن تدفقها اختُبر بحساب فعلي.

## 1. قواعد الربط

- استخدم Supabase Flutter SDK مع Project URL وPublishable/Anon key فقط داخل التطبيق.
- ممنوع وضع `service_role` أو أي مفتاح إداري داخل APK.
- كل عمليات المستخدم تمر عبر جلسة Supabase Auth وRLS.
- لا تسمح للتطبيق بتغيير `profiles.account_type` مباشرة؛ يبدأ الحساب عميلاً، والتحول إلى تاجر يتم بموافقة الإدارة.
- لا تعتمد على بيانات `user_metadata` لتحديد صلاحية المدير؛ صلاحية المدير مستقلة في جدول `admins`.
- استخدم أنواع `supabase/database.types.ts` مرجعاً لأسماء الجداول والأعمدة والدوال، وأعد توليدها بعد أي تغيير للمخطط.
- خزّن السعر النهائي في التطبيق على أنه USD من الحقل المرجعي، ولا تنفذ تحويل السعر بنفسك بطريقة تختلف عن قاعدة البيانات.
- لا تنفذ أي عملية شراء أو تفعيل اشتراك اعتماداً على نجاح واجهة المستخدم فقط؛ انتظر نتيجة RPC/قاعدة البيانات.

## 2. المصادقة والملف الشخصي

- تسجيل الحساب والدخول والخروج واستعادة كلمة المرور عبر `supabase.auth`.
- بيانات الحساب في `profiles`، وموقع البحث المفضل وعمـلة العرض محفوظان في الملف الشخصي.
- دور الحساب في `profiles.account_type`، ويجب قراءته بعد استعادة الجلسة.
- فحص صلاحية المدير عبر `is_current_user_admin()` عند الحاجة، مع استمرار الاعتماد على RLS في كل استدعاء.

## 3. استكشاف المنتجات والمتاجر — متاح للزائر والعميل

### `get_homepage_products(p_category_ids integer[], p_limit integer)`

يعيد المنتجات المعتمدة لقسم أو مجموعة أقسام، مع عدد المتاجر المؤهلة وأقل سعر USD. يحد الحد الأقصى للنتائج إلى 12، ويستبعد المتاجر غير الفعالة أو التجريبية أو التي لا تملك اشتراكاً صالحاً.

### `get_public_product_price_summaries(p_product_ids uuid[])`

يعيد لكل منتج عدد العروض المؤهلة وأقل سعر USD. استخدمه لإثراء بطاقات المنتجات دون قراءة جدول عروض المتاجر مباشرة.

### `get_public_shop_directory(p_lat double precision, p_lng double precision)`

يعيد دليل المتاجر العامة، ويمكن تمرير الإحداثيات لحساب المسافة والترتيب.

### `get_nearby_products(p_lat, p_lng, p_radius_km, p_category_id, p_brand_id, p_search, p_limit, p_offset)`

يعيد المنتجات التي لديها عروض منشورة مؤهلة، مع أقل سعر وعدد المتاجر والمسافة. معاملات الدالة بالترتيب:
- `p_lat`: double precision أو null
- `p_lng`: double precision أو null
- `p_radius_km`: numeric أو null
- `p_category_id`: integer أو null
- `p_brand_id`: integer أو null
- `p_search`: text أو null
- `p_limit`: integer
- `p_offset`: integer

### `get_nearby_offers(p_product_id, p_lat, p_lng, p_radius_km, p_min_price, p_max_price, p_currency, p_condition, p_in_stock_only, p_sort, p_limit, p_offset)`

يعيد عروض المتاجر لمنتج محدد مع بيانات المتجر والنسخة والسعر والتوفر والمسافة ووسائل الاتصال. لا تفترض أن ترتيب النتائج أو العملة الافتراضية ثابت؛ مرر الفلاتر المطلوبة صراحة.

### قراءات مباشرة عبر RLS

- `categories`, `brands`, `products`, `product_variants`, `accessory_compatibility`
- `products.specs` حقل JSONB للمواصفات الفنية على شكل كائن مفتاح/قيمة؛ القيم المعروضة نصوص، ولا ينبغي افتراض أن كل منتج يملك مواصفات مكتملة.
- `product_images`
- `mobile_operators`, `operator_services`
- `product_shop_reviews` للتقييمات المنشورة

استخدم صفحات مستقلة للكتالوج مع pagination، ولا تحمل كل المنتجات في الذاكرة دفعة واحدة.

## 4. الطلبات — العميل

### `place_shop_order(p_offer_id uuid, p_quantity integer, p_customer_name text, p_customer_phone text, p_customer_note text)`

ينشئ طلباً لمتجر واحد ويعيد:
- `order_id`
- `order_code`

تتحقق قاعدة البيانات من تسجيل الدخول، ونوع حساب العميل، وصحة الكمية وبيانات التواصل، وحالة العرض والمتجر والاشتراك، وتمنع العميل من الطلب من متجره الخاص.

### `customer_cancel_shop_order(p_order_id uuid)`

يلغي طلب العميل وفق حالات الإلغاء المسموح بها في قاعدة البيانات. لا تغيّر حالة الطلب مباشرة من التطبيق.

### الجداول المرتبطة

- قراءة طلبات العميل من `orders` مع `order_items` وفق RLS.
- إضافة تقييم بعد اكتمال الطلب في `product_shop_reviews`؛ التحقق من صاحب الطلب وحالته يتم في RLS.
- توجد سجلات تقييم اختبار في قاعدة التطوير؛ لا تُعامل كتقييمات سوق فعلية. اختبار إرسال تقييم من جلسة عميل حقيقية لا يزال مطلوباً.

## 5. عمليات التاجر

### `merchant_update_shop_order(p_order_id uuid, p_new_status text, p_merchant_note text)`

يحدث حالة طلب يخص التاجر مع ملاحظة اختيارية. استخدم حالات سير الطلب التي تعتمدها قاعدة البيانات، ولا تتجاوز التدرج المعتمد في واجهة التاجر.

### جداول التاجر

- `shops`: المتجر الرئيسي والفروع.
- `shop_contacts`: أرقام الهاتف ووسائل التواصل.
- `shop_products`: عروض المنتجات والأسعار والتوفر.
- `shop_branch_requests`: طلبات إنشاء الفروع.
- `shop_subscriptions`: حالة اشتراك المتجر.
- `subscription_payment_requests`: طلبات دفع الاشتراك.

كل عمليات الإدخال والتعديل يجب أن تتم وفق RLS والقيود الموجودة؛ لا تنسخ منطق التحقق الموجود في قاعدة البيانات إلى التطبيق باعتباره بديلاً عنها.

## 6. الإدارة

العمليات الإدارية التالية موجودة حالياً كـ RPC، ويجب ألا تظهر إلا في واجهة المدير:

- `admin_list_merchants()`
- `admin_review_merchant_application(p_application_id uuid, p_action text, p_admin_note text)`
- `admin_review_product_request(p_request_id uuid, p_action text, p_category_id integer, p_admin_note text)`
- `admin_review_shop_branch_request(p_request_id uuid, p_action text, p_admin_note text)`
- `admin_review_subscription_payment_request(p_request_id uuid, p_action text, p_admin_note text)`
- `admin_activate_shop_subscription(p_root_shop_id uuid, p_plan_code text, p_admin_note text)`
- `admin_set_usd_syp_rate(p_rate numeric, p_source text, p_captured_at timestamptz)`

لا تعتبر إخفاء عناصر الإدارة في واجهة Flutter حماية؛ صلاحية المدير يجب أن تُفرض من قاعدة البيانات.

## 7. قواعد التسعير

- `shop_products.price` هو السعر النهائي بالدولار.
- `shop_products.currency` يجب أن يبقى `USD`.
- يمكن تسجيل قيمة الإدخال الأصلية في `entered_price` و`entered_currency`.
- إدخال SYP يتحول إلى USD داخل قاعدة البيانات باستخدام سعر صرف حقيقي نشط وغير تجريبي.
- لا تستخدم سعراً منتهي الصلاحية أو تجريبياً، ولا تضع سعر صرف ثابتاً داخل التطبيق.
- العملة المفضلة للمستخدم تحدد طريقة عرض السعر فقط، ولا تغير العملة المخزنة.

## 8. التخزين والصور

- `product-images`: صور المنتجات.
- `shop-images`: صور المتاجر.
- استخدم Storage SDK وروابط عامة للقراءة.
- مسار صورة المتجر الحالي: `user_id/shop_id/logo.ext`.
- ارفع الصور بعد ضغطها، وتحقق من نوع الملف وحجمه.
- سياسات مسارات صور المتاجر صُححت في ترحيل 11 ديسمبر؛ لم يكتمل بعد اختبار رفع فعلي بحساب تاجر.

## 9. ما يجب إغلاقه قبل اعتماد العقد نهائياً

- اختبار التسجيل وتأكيد البريد واستعادة كلمة المرور.
- اختبار استدعاءات RPC بحساب anon وcustomer وmerchant وadmin.
- اختبار دورة الطلب من عميل إلى تاجر.
- اختبار الفروع والاشتراكات وطلبات الدفع.
- اختبار رفع صور المنتجات والمتاجر.
- تثبيت رسائل الأخطاء المتوقعة وأكوادها في طبقة repository داخل Flutter.
- إضافة اختبارات تكامل تمنع انحراف التطبيق عن هذا العقد.

## 10. قرار معماري مقترح للتطبيق

ابدأ Flutter بطبقات منفصلة:
1. `core/supabase`: إعداد العميل والجلسة.
2. `data/models`: نماذج مستمدة من أنواع قاعدة البيانات.
3. `data/repositories`: استدعاءات الجداول وRPC وStorage.
4. `features/auth`, `catalog`, `shops`, `orders`, `merchant`, `subscriptions`.
5. `app/router`: التنقل والحماية حسب حالة الجلسة والدور.

لا تضع استدعاءات Supabase مباشرة داخل Widgets، ولا تنشئ نسخة ثانية من منطق الطلب أو التسعير في Flutter.
