# البنية التقنية الحالية — جوال سوريا

هذه الوثيقة تصف ما هو موجود فعلياً، وتفصل بين التنفيذ الحالي والامتدادات المستقبلية.

## 1. مكونات النظام

### واجهة الويب
- HTML وCSS وJavaScript Modules.
- الصفحة الرئيسية: `site/index.html`.
- لوحات المستخدم والتاجر والمدير: `site/dashboards.js`.
- الواجهة عربية وRTL.
- الموقع منشور عبر GitHub Pages بواسطة GitHub Actions.
- لا يوجد إطار React/Vite في النسخة الحالية.

### Backend
- Supabase PostgreSQL 17.
- Supabase Auth.
- Supabase Storage.
- Row Level Security.
- PostgreSQL Functions وTriggers.
- PostGIS للبحث المكاني.

### تطبيق الهاتف
- Flutter هو الخيار المعتمد للمرحلة اللاحقة.
- لم يبدأ التطبيق بعد.
- يجب أن يعيد استخدام قواعد البيانات والصلاحيات والعمليات الخلفية نفسها، لا أن يعيد تنفيذ منطق التسعير أو الطلبات داخل العميل.

## 2. مجالات البيانات

- الهوية: `profiles`, `admins`.
- الجغرافيا: `governorates`, `syrian_admin_areas`.
- الكتالوج: `categories`, `brands`, `products`, `product_variants`.
- التوافق: `accessory_compatibility`.
- المتاجر: `shops`, `shop_contacts`, `shop_products`.
- طلبات الكتالوج: `product_requests`.
- الطلبات التجارية: `orders`, `order_items`.
- الفروع: `shop_branch_requests`.
- الاشتراكات: `shop_subscriptions`, `merchant_trial_claims`.
- الدفع اليدوي: `subscription_payment_settings`, `subscription_payment_requests`.
- الاتصالات: `mobile_operators`, `operator_services`.
- العملات: `exchange_rates`.
- الصور: Supabase Storage bucket `product-images`.

## 3. نموذج الكتالوج

يجب الفصل بين ثلاثة مفاهيم:

1. المنتج الأساسي: مثال هاتف Samsung Galaxy A15.
2. المتغير: اللون والذاكرة وسعة التخزين.
3. عرض المتجر: السعر والتوفر والحالة والمتجر والنسخة المعروضة.

لا ينشأ منتج أساسي جديد لمجرد اختلاف اللون أو الذاكرة إذا أمكن تمثيله بمتغير. التاجر لا ينشئ منتجات عامة مباشرة؛ يختار منتجاً معتمداً أو يرسل طلب إضافة للإدارة.

## 4. التسعير

- السعر النهائي في `shop_products.price` بالدولار فقط.
- العملة النهائية في `shop_products.currency` هي USD.
- إدخال SYP يتحول داخل قاعدة البيانات باستخدام سعر نشط وغير تجريبي من `exchange_rates`.
- تسجل بيانات الإدخال والتحويل في `entered_price`, `entered_currency`, `exchange_rate`, `exchange_rate_source`, `exchange_rate_at`.
- لا يرسل العميل سعر الصرف بوصفه مصدراً موثوقاً.
- يعرض الموقع USD أو SYP حسب تفضيل المستخدم، ولا يجوز التحويل إلى SYP دون سعر صالح.

## 5. البحث الجغرافي

- موقع المتجر محفوظ كـ PostGIS geography.
- موقع المستخدم يحفظ في `profiles.preferred_latitude` و`preferred_longitude` و`preferred_location_label` و`preferred_area_id`.
- يستطيع المستخدم اختيار GPS أو منطقة إدارية.
- RPCs البحث تعيد المسافة عند توفير إحداثيات.
- يجب توفير بحث يدوي حسب المحافظة والمنطقة عند رفض GPS.
- لا تعتبر إحداثيات مركز المنطقة الإدارية بديلاً عن عنوان المتجر الدقيق.

## 6. الصلاحيات

- RLS مفعل على جداول public.
- صلاحية المدير تعتمد على `admins` ودالة داخلية `private.is_admin()`.
- لا تعتمد الصلاحيات على user_metadata أو account_type وحده.
- التاجر يعدل بيانات متجره وعروضه فقط.
- طلبات العملاء وعمليات الحالة تتحقق من هوية الطرف وملكيته داخل RPC.
- صور المنتجات عامة للقراءة؛ الكتابة للمدير فقط.
- لا تضع service-role key في ملفات الواجهة.

## 7. النشر

- المستودع: `khaled3afan/Jawal`.
- الفرع: `main`.
- GitHub Actions يفحص JavaScript في الصفحة الرئيسية ولوحات التحكم، ثم ينشر محتويات `site/` إلى GitHub Pages.
- نجاح CI لا يغني عن اختبار المستخدم الفعلي.
- لا تُنفذ خطوات نشر على Netlify أو أي منصة أخرى.

## 8. قيود واستكمالات معروفة

- ملفات SQL الأصلية لثمانية migrations تاريخية غير موجودة في GitHub؛ راجع `docs/DATABASE_STATUS.md` قبل أي reset أو bootstrap جديد.
- لا يوجد سعر صرف حقيقي نشط.
- بيانات السوق الحالية تجريبية.
- صور المنتجات غير مضافة.
- تقييم المتاجر غير منفذ كمنظومة كاملة.
- لا يبدأ Flutter قبل استقرار الويب وقاعدة البيانات.
