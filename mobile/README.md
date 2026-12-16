# تطبيق جوال سوريا — Flutter

هذا التطبيق منفصل عن واجهة الويب الموجودة في `site/` ويستهلك مشروع Supabase نفسه.

## الحالة

هذه هي النسخة الأولية للواجهة (Prototype). تحتوي على:
- واجهة عربية باتجاه RTL.
- تبويبات الرئيسية والأقسام والمتاجر والحساب.
- تصميم أولي متوافق مع Material 3.
- تهيئة اختيارية لـ Supabase باستخدام متغيرات بناء عامة.

البيانات المعروضة في هذه النسخة ليست بيانات متجر فعلية، ولم يتم توصيل شاشات الكتالوج والمتاجر بقاعدة البيانات بعد.

## البناء

من مجلد `mobile`:

```bash
flutter pub get
flutter run
```

لبناء APK مع إعداد Supabase:

```bash
flutter build apk --release --dart-define=SUPABASE_URL=https://xcgyliicitfyersrkgza.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY
```

استخدم Publishable/anon key العام فقط. يمنع تماماً وضع `service_role` أو أي سر إداري داخل التطبيق.

## المعمارية القادمة

- `core/`: الإعداد والثيم والخدمات المشتركة.
- `features/`: ميزات التطبيق مقسمة حسب المجال.
- `data/repositories/`: طبقة مستقلة لاستدعاءات Supabase وRPC.
- لا تضع استدعاءات قاعدة البيانات داخل Widgets.
- استخدم RPC الموثقة في `../docs/FLUTTER_API_CONTRACT.md` ولا تعِد تنفيذ قواعد العمل داخل التطبيق.
