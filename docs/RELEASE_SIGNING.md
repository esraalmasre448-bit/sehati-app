# مفاتيح إصدار صحتي الموقّع

توجد مهمتا إصدار منفصلتان داخل GitHub Actions:

- `.github/workflows/flutter-android-release.yml`
- `.github/workflows/flutter-ios-release.yml`

كلتاهما تعملان يدوياً فقط، ولا تنشران تلقائياً عند كل commit. معرف التطبيق المعتمد لكليهما هو `com.sehati.app` حتى يبقى متوافقاً مع هوية تطبيق Android الأصلي.

## Android

يستخدم إصدار Flutter نفس مفتاح التوقيع الإنتاجي الموجود في إعدادات إصدار Android الأصلي:

- `KS_PASS`
- `KEYSTORE_B64`
يستخرج workflow المتغير `SEHATI_SIGNING_CERT_SHA256` تلقائياً من ملف keystore بعد فتحه والتحقق من alias `sehati`؛ هذا المتغير ليس secret مطلوباً إضافته يدوياً. يقارنه workflow بالبصمة المعتمدة `1cbc8c2975a022b86cd31bd55d959182e65bea93c55388195066dfe3667053af`، ثم يتحقق من تطابق APK الجديد ونسخة APK السابقة معها. أي اختلاف يوقف الإصدار؛ لا تستبدل المفتاح.
- `SEHATI_API_BASE_URL`

يجب أن يكون ملف keystore بصيغة PKCS12، وأن يحتوي alias باسم `sehati`، وأن يكون هو نفس المفتاح الذي وقّع النسخة المثبتة لدى المستخدمين. لا تنشئ مفتاحاً جديداً إذا كان الهدف تحديث التطبيق الحالي؛ اختلاف المفتاح يمنع التحديث فوق النسخة المثبتة.

## iOS

يتطلب إصدار IPA موقعاً عضوية Apple Developer فعالة، ومعرّف التطبيق `com.sehati.app`، وشهادة Apple Distribution وملف App Store provisioning profile صالحاً لهذا المعرّف.

أضف هذه الأسرار إلى GitHub Repository → Settings → Secrets and variables → Actions:

- `IOS_DISTRIBUTION_CERTIFICATE_P12`: محتوى ملف P12 بترميز Base64.
- `IOS_CERTIFICATE_PASSWORD`: كلمة مرور ملف P12.
- `IOS_PROVISIONING_PROFILE`: محتوى ملف mobileprovision بترميز Base64.
- `IOS_TEAM_ID`: Team ID من حساب Apple Developer.
- `SEHATI_API_BASE_URL`: رابط API النهائي ويجب أن يبدأ بـ `https://`.

لا تضع الشهادات أو كلمات المرور أو مفاتيح التوقيع في ملفات المشروع أو المحادثة. لا يمكن إنشاء IPA نهائي صالح للتوزيع قبل تفعيل حساب Apple Developer وإصدار الشهادة وملف provisioning profile.

## تشغيل إصدار

من GitHub افتح Actions، اختر workflow المطلوب، ثم Run workflow. بعد نجاحه ستجد الملف في Artifacts. لا تعتبر الملف نهائياً قبل التأكد من نجاح التوقيع وفحص هوية الحزمة وتجربة التثبيت والتحديث.

## تنبيه

نجاح بناء APK أو IPA لا يعني أن الـAPI منشور أو أن وظائف التطبيق اختُبرت مع قاعدة إنتاج. يجب ضبط `SEHATI_API_BASE_URL` بعد نشر الخادم، ثم إجراء اختبارات تكامل على بيانات تجريبية قبل استقبال بيانات صحية حقيقية.
