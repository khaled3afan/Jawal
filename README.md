# جوال سوريا

منصة سورية للهواتف والإكسسوارات، تربط المستخدمين بكتالوج موحد وأسعار المتاجر القريبة، مع أدوات لإدارة المتاجر والفروع وطلبات العملاء. المشروع في مرحلة تطوير واختبار، وليس جاهزاً للإطلاق التجاري.

## الحالة الحالية

- واجهة ويب عربية متجاوبة مبنية بـ HTML وCSS وJavaScript Modules.
- المصادقة وقاعدة البيانات عبر Supabase.
- الاستضافة المعتمدة: GitHub Pages.
- بدأ تأسيس تطبيق Flutter في المجلد `mobile/` على الفرع `flutter/initial-prototype`؛ النسخة الحالية نموذج واجهات أولي غير مربوط بعد ببيانات Supabase.
- بيانات الكتالوج والمتاجر الحالية تجريبية، ولا تمثل أسعار السوق أو عروضاً تجارية مؤكدة.

روابط:
- الموقع: https://www.icotl.com/
- المستودع: https://github.com/khaled3afan/Jawal
- حالة المشروع: [PROJECT_STATUS.md](PROJECT_STATUS.md)
- خارطة الطريق: [docs/ROADMAP.md](docs/ROADMAP.md)
- مواصفات المنتج: [docs/PRODUCT_SPEC.md](docs/PRODUCT_SPEC.md)
- حالة قاعدة البيانات: [docs/DATABASE_STATUS.md](docs/DATABASE_STATUS.md)

## التقنية

- Frontend: HTML / CSS / JavaScript Modules.
- Backend: Supabase PostgreSQL 17.
- Authentication: Supabase Auth.
- Storage: Supabase Storage.
- Database security: RLS, database functions and triggers.
- Deployment: GitHub Pages via GitHub Actions.

Supabase project: `xcgyliicitfyersrkgza`  
Supabase URL: `https://xcgyliicitfyersrkgza.supabase.co`

يُستخدم المفتاح العام Publishable Key في المتصفح فقط. يمنع وضع service-role أو أي مفتاح سري في ملفات الواجهة.

## قرارات المنتج الثابتة

1. التصفح العام متاح دون تسجيل.
2. الكتالوج مركزي؛ المنتج الأساسي منفصل عن المتغيرات وعروض المتاجر.
3. التاجر يدير متجراً رئيسياً وفروعه من حساب واحد.
4. أسعار عروض التجار تحفظ بالدولار الأمريكي فقط.
5. يمكن إدخال السعر بالليرة السورية، لكن التحويل إلى USD يتم داخل قاعدة البيانات باستخدام سعر صرف إداري حقيقي وغير تجريبي.
6. المستخدم يختار عملة العرض USD أو SYP.
7. لا توجد مدفوعات إلكترونية أو شحن داخل التطبيق في النسخة الأولى؛ يتواصل العميل والمتجر لتأكيد الطلب والاستلام.
8. لا تظهر المتاجر التجريبية والعروض التجريبية في الكتالوج العام.
9. تطبيق Flutter مشروع مستقل داخل `mobile/` ويستهلك Supabase نفسه؛ لا يغيّر بنية الويب أو قاعدة البيانات دون حاجة.

## تشغيل وتطوير المشروع

- مصدر الصفحة الرئيسية: `site/index.html`
- لوحات التحكم: `site/dashboards.js`
- ترحيلات قاعدة البيانات: `supabase/migrations/`
- الأنواع المولدة من المخطط الحالي: `supabase/database.types.ts`
- فحوصات قاعدة البيانات: `supabase/tests/smoke.sql`
- إعداد النشر: `.github/workflows/deploy-pages.yml`

كل تغيير في قاعدة البيانات يجب أن يرافقه ملف Migration موثق ومتوافق مع سجل Supabase. لا تنفذ `db reset` أو إعادة بناء للمخطط قبل استكمال استعادة ملفات الترحيلات التاريخية الثمانية المفقودة والمذكورة في [حالة قاعدة البيانات](docs/DATABASE_STATUS.md).

## النشر

يتم النشر إلى GitHub Pages عبر GitHub Actions. يفحص المسار الحالي صياغة JavaScript في الصفحة الرئيسية ولوحات التحكم قبل رفع ملفات الموقع. لا تستخدم أي خدمة استضافة أخرى ضمن مسار النشر المعتمد.

## قواعد العمل

- لا تعتبر الميزة مكتملة لمجرد وجود واجهة لها؛ يجب اختبار الواجهة والبيانات والصلاحيات.
- لا تستخدم بيانات الاختبار أو أسعار الصرف التجريبية على أنها بيانات سوق حقيقية.
- لا تعدل صلاحيات RLS أو دوال SECURITY DEFINER دون مراجعة أمنية.
- حدّث `PROJECT_STATUS.md` و`docs/ROADMAP.md` بعد كل مهمة تم التحقق منها.
