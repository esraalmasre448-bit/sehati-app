# الطريق الصحي — Firestore Database V2

## الهدف والنطاق
هذه ترقية إضافية فوق مشروع Firebase الحالي `sehati-92e5e` وليست قاعدة جديدة. لا تحذف أو تعيد إنشاء أي مجموعة أو وثيقة قائمة. Firebase Spark متوافق مع Firestore/Auth؛ لا تعتمد هذه الحزمة على Cloud Functions أو Blaze.

Firestore schemaless: لا يوجد زر لإنشاء schema مسبقاً. تنشأ المجموعات عند أول كتابة مصرح بها. هذا الملف يحدد عقد البيانات، بينما `firestore.rules` يطبق حدود الوصول و`firestore.indexes.json` يحتفظ بالفهرسة المركبة الحالية.

## المجموعات الحالية التي يجب الحفاظ عليها
- الهوية: `users/{uid}`, `doctors/{uid}`, `doctorPrivate/{uid}`
- الإدارة والإعداد: `config/admin`, `config/contact`, `config/developer`
- الفروع: `doctorBranches/{doctorUid}/items/{branchId}`
- المواعيد والطوابير: `appointments/{appointmentId}`, `queues/{doctorUid}_{yyyy-MM-dd}`
- السجل الطبي: `healthProfiles/{patientUid}`, `healthAccessGrants/{patientUid}/doctors/{doctorUid}`, `prescriptions/{id}`, `familyProfiles/{patientUid}/members/{memberId}`, `medicationReminders/{patientUid}/items/{itemId}`
- التواصل: `conversations/{conversationId}`, `messages/{messageId}`, `fcmTokens/{tokenId}`
- الاشتراكات: `subscriptions/{providerUid}`, `renewalRequests/{requestId}`, `subscriptionHistory/{eventId}`
- التفضيلات: `favorites/{uid}/doctors/{doctorUid}`
- التوافق القديم: `slots/{legacyId}` (مغلق للكتابة الجديدة)

## مجموعات V2 المضافة في العقد
كل التواريخ Firestore Timestamp، وكل الأحداث ذات المعرفات العشوائية غير قابلة للتعديل أو الحذف من العميل.

### 1) `notificationInbox/{uid}/items/{notificationId}`
حقول مقترحة:
- `type`: appointment | queue | message | prescription | follow_up | system
- `title`, `body`: نصوص قصيرة
- `entityId`, `entityType`: مرجع داخلي اختياري
- `createdAt`: Timestamp
- `read`: Boolean
- `readAt`: Timestamp أو null
- `deliveryStatus`: pending | sent | failed (خادمي فقط)
الوصول: صاحب الحساب يقرأ ويحدّث read/readAt فقط. إنشاء الإشعار وحالة الإرسال للخادم الموثوق فقط.

### 2) `medicalRecordEvents/{patientUid}/items/{eventId}`
حقول:
- `patientUid`, `doctorUid`, `appointmentId`
- `eventType`: visit | diagnosis | measurement | allergy | attachment | note
- `title`, `description`
- `occurredAt`, `createdAt`: Timestamp
- `createdBy`, `source`
- `attachmentPath`: مسار Firebase Storage اختياري، لا تخزن ملفات أو base64 في Firestore
الوصول: المريض والطبيب الذي يملك منحة وصول طبية سارية فقط. كتابة الأحداث عبر خدمة موثوقة بعد التحقق من العلاقة والموافقة.

### 3) `clinicStaff/{clinicUid}/members/{memberUid}`
حقول:
- `uid`, `clinicUid`, `role`: owner | manager | receptionist | clinician
- `branchIds`: قائمة فروع مسموحة
- `permissions`: خريطة صلاحيات محددة
- `status`: invited | active | suspended
- `createdAt`, `updatedAt`, `createdBy`
الوصول: لا يستطيع عميل Android إنشاء أو تعديل العضويات في هذه المرحلة. إدارة العضويات تتطلب عملية خادمية موثوقة قبل تفعيل الواجهة.

### 4) `appointmentEvents/{appointmentId}/items/{eventId}`
حقول:
- `appointmentId`, `actorUid`, `actorRole`
- `fromStatus`, `toStatus`, `eventType`
- `reason`, `createdAt`
الوصول: المريض والطبيب المرتبطان بالموعد والإدارة يقرؤون التاريخ. الإنشاء خادمي فقط لضمان عدم تزوير انتقالات الحالة.

### 5) `auditLogs/{eventId}`
حقول:
- `actorUid`, `action`, `targetType`, `targetId`
- `metadata` (منقح من الأسرار والبيانات الطبية غير اللازمة)
- `createdAt`, `requestId`
الوصول: الإدارة تقرأ فقط؛ كل الكتابة خادمية. لا تخزن كلمات مرور أو رموز FCM أو مفاتيح أو محتوى طبي حساس في السجل.

### 6) `paymentReceipts/{receiptId}`
حقول:
- `providerUid`, `requestId`, `months`, `amount`, `currency`
- `paymentMethod`, `reference`, `status`: submitted | verified | rejected
- `submittedAt`, `reviewedAt`, `reviewedBy`
الوصول: صاحب الاشتراك والإدارة يقرآن. الإنشاء والتحقق والتعديل خادمي فقط. لا تخزن أرقام بطاقات أو بيانات مصرفية سرية أو صور QR مشفرة داخل المستند.

## ضمانات أمنية
- UID من Firebase Auth هو هوية الحساب؛ لا تستخدم البريد أو الهاتف كمفتاح وثيقة.
- لا تمنح العميل صلاحية كتابة الطابور أو تأكيد الدفع أو إنشاء سجل تدقيق أو تغيير تاريخ الموعد.
- قراءة الطابور مقصورة على الطبيب صاحب الطابور والمرضى الذين لديهم موعد فعلي لذلك الطبيب/التاريخ؛ لا يستطيع أي مستخدم مسجل استعراض طوابير الآخرين.
- الوصفات والأحداث الطبية وسجل تغييرات الموعد append-only. التصحيح يكون بحدث جديد أو إبطال بسبب واضح.
- لا يستخدم تطبيق Android حالياً Firebase Storage SDK ولا يرفع ملفات طبية إليه. أضيفت `storage.rules` بقفل كامل (`read/write: false`) حتى لا يستطيع أي عميل رفع أو قراءة ملفات قبل بناء مسار مرفقات طبي آمن واختباره.
- لا تستخدم `allow read, write: if true` ولا تفتح قواعد عامة.
- لا تنشر تغييرات القواعد قبل نجاح Firebase Emulator tests ومراجعة قواعد Storage أيضاً.

## ما تم في هذه الحزمة
- إضافة قواعد وصول مقيدة للمجموعات الست أعلاه إلى `firestore.rules`.
- قواعد الكتابة للمجموعات الخادمية مقفلة افتراضياً؛ صندوق الإشعارات يسمح للمستخدم بقراءة إشعاراته ووضع علامة مقروء فقط.
- الفهارس المركبة الحالية محفوظة دون تغيير غير مبرر؛ أضف فهرساً فقط عندما يطابق استعلاماً فعلياً من التطبيق.
- لا توجد عملية ترحيل بيانات أو حذف أو إنشاء وثائق إنتاجية.
- لا يعني وجود المسارات في القواعد أن شاشات التطبيق أو عمليات التسليم أصبحت منفذة. يجب ربط كل ميزة بعملية موثوقة واختبارها قبل إعلانها جاهزة.

## ترتيب النشر الآمن
1. راجع PR وقارن التغييرات مع `main`.
2. شغّل اختبارات Firestore وStorage Emulator على القواعد الجديدة والقديمة؛ الاختبارات الحالية تتأكد من رفض رفع الملفات من المريض والطبيب والمستخدم غير المسجل.
3. `storage.rules` تمنع حالياً كل وصول من العملاء إلى Storage؛ لا تفعّل المرفقات الطبية قبل بناء مسار مخصص واختبار الملكية والموافقة ونوع/حجم الملف عبر Storage Emulator.
4. بعد نجاح الاختبارات، انشر `firestore.rules` و`firestore.indexes.json` إلى المشروع الحالي `sehati-92e5e` من Firebase Console أو Firebase CLI. لا تنشئ مشروعاً جديداً.
5. لا تحتاج المجموعات إلى إنشاء يدوي؛ تظهر عند أول كتابة صحيحة.
6. فعّل كتابة البيانات من Worker موثوق بعد إضافة اختبارات مصادقة وصلاحيات؛ لا تضع service-account credentials في التطبيق أو المستودع.
7. اختبر إشعاراً، حجزاً، موافقة طبيب، تحديث طابور، سجل موعد، قراءة سجل طبي بصلاحية وسحبها، ثم اختبر حساباً لا يملك الصلاحية.
8. انشر APK بعد التحقق من endpoint العامل وإجراء اختبار حي.

## حدود Spark
هذه الحزمة لا تستخدم Cloud Functions. عمليات الخادم الموثوق يجب أن تنفذها Cloudflare Worker الموجود في المشروع أو آلية موثوقة أخرى مع أقل الصلاحيات. لا يمكن لقواعد Firestore وحدها إرسال FCM أو توليد إشعار تلقائي أو فرض منطق خادمي معقد.
