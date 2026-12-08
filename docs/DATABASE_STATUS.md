# حالة قاعدة البيانات — جوال سوريا

آخر فحص مباشر: 8 ديسمبر 2026  
المشروع: `jawwal-syria`  
Project ID: `xcgyliicitfyersrkgza`  
PostgreSQL: 17.12  
Region: `eu-central-1`

## 1. الجداول الفعلية

تم التحقق من وجود 24 جدولاً في schema `public`، وجميعها مفعّل عليها RLS:

| الجدول | الاستخدام |
|---|---|
| `profiles` | الملف الشخصي ونوع الحساب والعملة والموقع المحفوظ |
| `merchant_applications` | طلبات حساب التاجر ومراجعة الإدارة قبل منح الصلاحية |
| `admins` | صلاحيات الإدارة |
| `governorates` | المحافظات السورية |
| `syrian_admin_areas` | المناطق والنواحي ومراكزها الجغرافية |
| `categories` | التصنيفات الرئيسية والفرعية |
| `brands` | العلامات التجارية |
| `products` | المنتجات الأساسية |
| `product_variants` | اللون والذاكرة والتخزين |
| `accessory_compatibility` | ربط الإكسسوارات بالأجهزة المتوافقة |
| `product_requests` | طلبات إضافة المنتجات |
| `shops` | المتاجر الرئيسية والفروع |
| `shop_contacts` | وسائل اتصال المتاجر |
| `shop_products` | عروض المتاجر والأسعار والتوفر |
| `orders` | طلبات العملاء |
| `order_items` | تفاصيل الطلب ولقطة السعر |
| `mobile_operators` | شركات الاتصالات |
| `operator_services` | الباقات والخدمات والأكواد |
| `exchange_rates` | أسعار الصرف ومصدرها وتاريخها |
| `shop_subscriptions` | اشتراكات المتاجر |
| `merchant_trial_claims` | استحقاق التجربة المجانية |
| `shop_branch_requests` | طلبات إنشاء الفروع |
| `subscription_payment_settings` | إعدادات وسائل الدفع والأسعار |
| `subscription_payment_requests` | طلبات دفع الاشتراكات |

مخطط `private` يحتوي على دوال داخلية للتحقق من المدير والاشتراك. مخطط `storage` يحتوي على bucket باسم `product-images`.

## 2. العلاقات الرئيسية

- `profiles.id` مرتبط بـ `auth.users.id`.
- `admins.user_id` مرتبط بـ `auth.users.id`.
- `products.category_id` → `categories.id`.
- `products.brand_id` → `brands.id`.
- `product_variants.product_id` → `products.id`.
- `accessory_compatibility.accessory_id` و`phone_id` → `products.id`.
- `shops.owner_id` → `auth.users.id`.
- `shops.parent_shop_id` و`root_shop_id` يربطان الفروع بالمتجر الرئيسي.
- `shop_products.shop_id` → `shops.id`.
- `shop_products.product_id` → `products.id`.
- `shop_products.variant_id, product_id` مرتبطان بنسخة المنتج.
- `orders` تربط العميل والتاجر والمتجر.
- `order_items` تحفظ لقطة المنتج والمتغير والسعر وقت الطلب.
- `shop_subscriptions` و`subscription_payment_requests` تربطان الاشتراك بالمتجر الرئيسي وصاحب الحساب.

## 3. الأعداد الحالية — بيانات تجريبية

أكد المستخدم أن جميع البيانات الحالية تجريبية. لا تُستخدم هذه السجلات لتقديم أسعار أو متاجر على أنها حقيقية.

| الكيان | العدد |
|---|---:|
| profiles | 7 |
| admins | 1 |
| governorates | 14 |
| syrian_admin_areas | 334 |
| brands | 18 |
| categories | 12 |
| products | 215 |
| product_variants | 12 |
| accessory_compatibility | 6 |
| shops | 5 |
| shop_contacts | 4 |
| shop_products | 11 |
| orders | 1 |
| order_items | 1 |
| product_requests | 3 |
| shop_subscriptions | 3 |
| subscription_payment_requests | 1 |
| shop_branch_requests | 0 |
| merchant_trial_claims | 0 |

من المنتجات الـ211: 149 هاتفاً، 62 إكسسواراً، ولا توجد أجهزة لوحية معتمدة.  
لا توجد صور مخزنة في bucket `product-images`، وجميع حقول `products.image_url` فارغة.  
يوجد عرضان تجريبيان ضمن 11 عرضاً، و6 عروض نشطة مرتبطة بمتاجر غير تجريبية.  
لا يوجد سعر صرف USD/SYP حقيقي نشط. بيانات المشغلين وخدماتهم تجريبية.

لم تُحذف البيانات التجريبية خلال هذه المراجعة؛ لا تؤثر على إصلاح JavaScript أو سلامة المخطط. يجب تنظيفها أو استبدالها ببيانات حقيقية قبل الإطلاق العام، مع الإبقاء على بيانات الدليل الجغرافي والبنية المرجعية.

## 4. التسعير

- `shop_products.price` قيمة USD النهائية.
- `shop_products.currency` يجب أن تكون USD.
- الحقول `entered_price`, `entered_currency`, `exchange_rate`, `exchange_rate_source`, `exchange_rate_at` تحفظ بيانات الإدخال والتحويل.
- Trigger `touch_shop_product()` يجلب سعر USD/SYP النشط وغير التجريبي من `exchange_rates` على الخادم.
- إدخال SYP يفشل عمداً إذا لم يوجد سعر صرف إداري حقيقي صالح.
- لا توجد حالياً قيمة صرف حقيقية نشطة؛ لا تفعّل إدخال SYP قبل اعتماد مصدر وسعر حقيقيين.

## 5. الأمان وRLS

- RLS مفعّل على الجداول الـ24.
- عدد سياسات public المسجلة: 70.
- مخزن الصور: `product-images`، عام للقراءة، والرفع/التعديل/الحذف للمدير فقط.
- دالة المدير الداخلية: `private.is_admin()`.
- يبدأ كل حساب جديد بنوع `customer`؛ لا يُمنح `merchant` إلا عبر مراجعة طلب وموافقة المدير.
- صلاحية المدير لا تعتمد على user_metadata أو account_type.

### تحذيرات Supabase

1. Leaked Password Protection معطّل. يلزم تفعيله من إعدادات Supabase Auth.
2. ثماني دوال SECURITY DEFINER قابلة للاستدعاء من authenticated؛ بعضها RPCs مقصودة ومحمية بفحوص صلاحيات داخلية. الدوال هي:
   - `admin_list_merchants()`
   - `admin_set_usd_syp_rate(...)`
   - `customer_cancel_shop_order(...)`
   - `is_current_user_admin()`
   - `merchant_update_shop_order(...)`
   - `place_shop_order(...)`
   - `submit_merchant_application(...)`
   - `admin_review_merchant_application(...)`

   هذه الدوال مستخدمة كـ RPCs. المنطق الذي تمت مراجعته يفرض تحققاً داخلياً من صلاحية المدير أو هوية المستخدم وملكية الطلب/العرض. لا تُلغَ صلاحيات EXECUTE دون تعديل الواجهة والبديل الخلفي واختبارهما.
3. لا توجد تحذيرات أداء بعد إضافة الفهارس الخمسة التالية:
   - `order_items_offer_id_idx`
   - `order_items_product_id_idx`
   - `order_items_variant_id_idx`
   - `orders_shop_id_idx`
   - `shop_products_variant_product_idx`

## 6. سجل الترحيلات — مهم جداً

سجل Supabase يحتوي حالياً على 27 migration مطبقة. مجلد `supabase/migrations` في GitHub يحتوي على 27 ملفاً نشطاً متطابقاً مع السجل.

ثمانية ترحيلات تاريخية موجودة في سجل Supabase لكن ملفات SQL الأصلية غير موجودة في GitHub:

- `20261204225631_jawwal_syria_core_schema`
- `20261205005205_enforce_usd_shop_pricing_and_restrict_admin_rpc`
- `20261205005218_convert_merchant_prices_to_usd_before_save`
- `20261205005237_add_operator_content_and_exchange_rate_catalog`
- `20261205005320_move_admin_helper_out_of_exposed_schema`
- `20261205005911_seed_demo_accounts_shops_offers_and_requests`
- `20261205010040_hide_demo_shops_from_public_catalog`
- `20261205010937_add_account_preferences_and_profile_signup_trigger`

سجل Supabase يعرض version وname فقط ولا يخزن SQL الأصلي. جرى البحث في سجل GitHub السابق والسياق السابق للمشروع، ولم يُعثر على النص الأصلي لهذه الترحيلات.

**ممنوع حالياً** تنفيذ `supabase db reset` أو إعادة إنشاء قاعدة البيانات أو تغيير سجل الترحيلات قسرياً. قاعدة البيانات الحالية تعمل، لكن إعادة إنشائها من ملفات المستودع وحدها غير موثوقة حتى استعادة هذه الترحيلات أو إعداد baseline كامل قابل لإعادة البناء واختباره على قاعدة منفصلة.

### الترحيلات التي تمت مزامنتها أو إضافتها

- توحيد أسماء 13 ملفاً مع الإصدارات المسجلة في Supabase.
- `20261208153329_product_images_storage_bucket.sql`
- `20261208160232_add_missing_foreign_key_indexes.sql`
- `20261208160237_add_shop_city_area_fields_reconciled.sql`

تم تطبيق آخر ترحيلين عبر Supabase، وأصبحا مسجلين في سجل المشروع.

## 7. فحوصات قابلة للتكرار

- ملف فحوصات read-only: `supabase/tests/smoke.sql`.
- تم تشغيله على قاعدة المشروع ونجح دون تعديل بيانات.
- اختُبر تحويل 150,000 SYP إلى 10.00 USD بسعر صرف اختباري 15,000 داخل معاملة ROLLBACK؛ لم تبقَ أي بيانات اختبار إضافية.
- النتيجة: 23 جدول public، و69 سياسة RLS، و211 منتجاً معتمداً، و11 عرضاً نشطاً، و0 صور في مخزن المنتجات.
- تعريفات TypeScript المولدة من المخطط الحالي: `supabase/database.types.ts`.

## 8. خطوات الاستكمال

1. استعادة SQL الأصلي للترحيلات التاريخية الثمانية أو بناء baseline موثق ومختبر.
2. توليد ومراجعة مخطط كامل للدوال والقيود والفهارس والسياسات والـ triggers.
3. اختبار RLS بأدوار anon/customer/merchant/admin.
4. تفعيل Leaked Password Protection.
5. اعتماد سعر صرف حقيقي.
6. إدخال بيانات سوق فعلية وصور وتوافقات.
7. اختبار تدفقات الطلبات والفروع والاشتراكات والدفع.
8. عدم بدء Flutter قبل استقرار هذه النقاط.


## 9. خطة استعادة المخطط (مضافة 8 ديسمبر 2026)

أُضيف دليل تنفيذي آمن في `docs/SCHEMA_RECOVERY.md`. يحدد طريقة أخذ نسخة schema-only من قاعدة الإنتاج باستخدام Supabase CLI، ومراجعتها، ثم اختبار استعادتها على بيئة منفصلة قبل اعتماد baseline.

لم يتم إنشاء Supabase Branch أو Project جديد، ولم تُنفذ أي عملية DDL أو reset أو restore على قاعدة الإنتاج. لم تُحذف بيانات، ولم تُنشأ ترحيلات بديلة تخمينية.

**القرار:** لا يُعتمد baseline ولا تُعلن قابلية إعادة البناء مكتملة حتى ينجح استرجاع النسخة على قاعدة اختبار فارغة، وتُطابق الجداول والسياسات والدوال والقيود والفهارس والـ triggers، وتنجح اختبارات الأدوار. راجع [دليل استعادة المخطط](SCHEMA_RECOVERY.md).


## تحديث إعادة تأسيس migrations — 8 ديسمبر 2026

- تم تطبيق `jawal_schema_baseline` على الإنتاج بالإصدار `20261208172944`.
- سجل Supabase ومجلد `supabase/migrations` متطابقان: 25/25.
- baseline النشط: `supabase/migrations/20261208172944_jawal_schema_baseline.sql`.
- snapshot: `supabase/schema_snapshot.sql`.
- النسخة المرشحة المختبرة: `supabase/recovery/baseline_candidate.sql`.
- أرشيف 16 ترحيلاً أصلياً متاحاً: `supabase/recovery/archive/migrations/`.
- ملفات الترحيلات التاريخية الـ24 السابقة أصبحت no-op في المسار النشط؛ الثمانية التي لم يُعثر على SQL الأصلي لها موثقة كـ placeholders وليست النسخ الأصلية.
- baseline أُعيد تشغيله مرتين في مخططات ظل داخل معاملة انتهت بـ ROLLBACK، دون بقاء كائنات مؤقتة.
- نجح `supabase/tests/smoke.sql`: 23 جدول public، 69 سياسة RLS، 211 منتجاً، 11 عرضاً نشطاً، و0 صورة منتج.
- فحص ما بعد التطبيق أكد 23/23 جدولاً عليها RLS، و24 دالة موزعة بين public/private، و9 مشغلات public، ومشغلين على auth.users، ووجود bucket صور المنتجات.
- لم تُحذف بيانات أو حسابات، ولم يتم إنشاء مورد Supabase مدفوع أو تنفيذ أي عمل على Netlify.

### متابعات أمنية/وظيفية
- تفعيل Leaked Password Protection من إعدادات Supabase Auth.
- مراجعة صلاحيات 6 دوال SECURITY DEFINER قابلة للتنفيذ من authenticated قبل أي تغيير.
- مراجعة مشغلي auth.users المكررين واختبار signup.
- اختبار فعلي لحسابات customer/merchant/admin وتدفق الطلبات.
- سعر USD/SYP الحقيقي غير متوفر حالياً، لذا إدخال SYP يظل معطلاً.


## 10. طلبات حساب التاجر — 8 ديسمبر 2026

- التسجيل كتاجر لا يمنح دور التاجر. كل حساب جديد ينشأ أولاً بدور `customer`.
- اختيار «تقديم طلب حساب تاجر» أثناء التسجيل ينشئ طلباً بحالة `pending` عبر مشغل إنشاء الحساب، حتى عند تفعيل تأكيد البريد وعدم وجود جلسة فورية.
- يستطيع المستخدم الحالي تقديم الطلب من حسابه، ومتابعة الحالة وملاحظة الإدارة.
- أضيفت لوحة «طلبات التجار» للمدير مع الموافقة أو الرفض.
- عند الموافقة فقط، يغيّر RPC المحمي نوع الحساب إلى `merchant`. Trigger منع تغيير الدور يسمح بهذا التغيير للمدير فقط.
- جدول `merchant_applications` عليه RLS: صاحب الطلب والمدير فقط يستطيعان القراءة، ولا توجد صلاحيات كتابة مباشرة للعميل.
- اختبارات SQL داخل معاملات ROLLBACK أكدت: إنشاء طلب واحد رغم وجود مشغلي auth.users، بقاء الحساب customer قبل الموافقة، منع المستخدم من تغيير دوره، نجاح موافقة المدير، ومنع المستخدم العادي من مراجعة الطلب.
- اختبار التقديم المتكرر يعيد الطلب المعلق نفسه ولا ينشئ سجلات مكررة.
- migration: `20261208175930_merchant_application_approval_flow` و`20261208180106_consolidate_merchant_application_read_policy`.
- سجل Supabase وملفات GitHub متطابقان حالياً: 27/27 migration.
- آخر فحص smoke: 24 جدول public، 70 سياسة RLS، 215 منتجاً معتمداً، 12 متغيراً، 6 علاقات توافق، 11 عرضاً نشطاً، و0 صور مخزنة.
