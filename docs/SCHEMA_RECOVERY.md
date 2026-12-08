# استعادة مخطط قاعدة البيانات وسجل الترحيلات

الحالة: **قيد الاستكمال — لا تعتبر قاعدة البيانات قابلة لإعادة البناء بعد**  
آخر مراجعة: 8 ديسمبر 2026  
Supabase project ref: `xcgyliicitfyersrkgza`

## لماذا نحتاج هذه الخطوة؟

قاعدة الإنتاج تحتوي على 24 ترحيلاً مطبقاً، بينما المستودع لا يحتوي إلا على 16 ملف ترحيل. ثمانية ملفات تاريخية مفقودة، وسجل Supabase يحتفظ بأسمائها وإصداراتها فقط، لا بنص SQL الأصلي. لا يجوز اختراع بدائل لهذه الملفات أو اعتبار ملفات توثيق المخطط بديلاً عن الترحيلات.

## الإجراء الآمن المعتمد

1. أخذ نسخة schema-only من قاعدة الإنتاج الحالية، دون نسخ بيانات المستخدمين أو البيانات التجريبية.
2. حفظ النسخة في ملف مستقل خارج مجلد migrations أولاً، حتى لا تطبق تلقائياً على أي بيئة.
3. مراجعة النسخة يدوياً للتأكد من احتوائها على:
   - مخططي `public` و`private` وكل الجداول والأعمدة والقيود والفهارس.
   - الأنواع المخصصة وEnums.
   - الدوال وخصائص `SECURITY DEFINER` و`search_path`.
   - Triggers وRLS policies وGRANT/REVOKE.
   - إعدادات Storage ذات الصلة.
4. عدم إدراج بيانات `auth.users` أو كلمات المرور أو رموز الجلسات أو أسرار Vault في مستودع Git.
5. إنشاء بيئة اختبار منفصلة بعد التحقق من التكلفة. لا تنشأ Supabase Branch أو Project مدفوع دون إظهار التكلفة والحصول على موافقة صريحة.
6. استعادة الـ schema snapshot في بيئة الاختبار فقط، ثم تشغيل `supabase/tests/smoke.sql` واختبارات الأدوار وواجهات RPC.
7. مقارنة المخطط المستعاد مع الإنتاج. لا يعتمد baseline قبل تطابق الجداول والقيود والفهارس والسياسات والدوال والـ triggers.
8. بعد نجاح الاختبار، توضع نسخة baseline في مسار موثق، ويُعتمد أسلوب ترحيلات موحد للمستقبل. لا تُعد كتابة سجل الترحيلات في الإنتاج لمجرد جعل الأرقام متطابقة.

## أخذ نسخة schema-only

يتطلب ذلك Supabase CLI وDocker Desktop واتصال قاعدة بيانات من لوحة Supabase. استخدم Session Pooler عادةً، أو الاتصال المباشر إذا كانت الشبكة تدعم IPv6.

على Windows PowerShell، عيّن سلسلة الاتصال في متغير جلسة مؤقت، ولا تضعها في ملف أو commit:

```powershell
$env:DB_URL = "postgresql://postgres.[PROJECT-REF]:[YOUR-PASSWORD]@[POOLER-HOST]:5432/postgres"
supabase --version
supabase db dump --db-url $env:DB_URL -f supabase/schema_snapshot.sql
Remove-Item Env:DB_URL
```

على macOS/Linux:

```bash
export DB_URL='postgresql://postgres.[PROJECT-REF]:[YOUR-PASSWORD]@[POOLER-HOST]:5432/postgres'
supabase --version
supabase db dump --db-url "$DB_URL" -f supabase/schema_snapshot.sql
unset DB_URL
```

هذه الأوامر تنتج dump للمخطط فقط؛ لا تستخدم خيار `--data-only`. لا تشغّل الملف على الإنتاج. راجع الملف قبل حفظه، ولا ترفع أي أسرار أو بيانات حساسة إلى Git.

## فحوصات قبل اعتماد baseline

- [ ] يحتوي dump على كل جداول `public` وعددها الحالي 23.
- [ ] يحتوي على دوال مخطط `private` وسياسات RLS الـ69.
- [ ] يحتوي على جميع الأنواع المخصصة والـ triggers والقيود والفهارس.
- [ ] تم التحقق من إعدادات Storage ووجود bucket `product-images` وسياساته.
- [ ] لم تُضمّن بيانات المستخدمين أو بيانات الجلسات أو الأسرار.
- [ ] تم استرجاع dump على قاعدة اختبار فارغة بنجاح.
- [ ] نجح `supabase/tests/smoke.sql` واختبار صلاحيات anon/customer/merchant/admin.
- [ ] تمت مقارنة المخطط المستعاد مع الإنتاج وتوثيق أي اختلاف.

## الوضع الحالي

- لم يُنشأ فرع أو مشروع Supabase جديد.
- لم يُنفذ reset أو restore أو أي DDL على قاعدة الإنتاج ضمن هذه الخطوة.
- لم تُحذف أي بيانات.
- لم تُنشأ ملفات ترحيل تخمينية.
- لا يزال استرجاع النصوص التاريخية الثمانية أو اعتماد baseline مختبر عملاً مفتوحاً.

## مراجع Supabase الرسمية

- [Backup and Restore using the CLI](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore)
- [Database Migrations](https://supabase.com/docs/guides/deployment/database-migrations)
