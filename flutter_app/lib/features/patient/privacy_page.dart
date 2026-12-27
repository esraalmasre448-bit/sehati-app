import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../core/api/api_client.dart';
import '../../core/notifications/medication_reminder_service.dart';

/// Privacy information for the centralized API version of Tareeq Sehati.
/// This page intentionally avoids promising storage, deletion or sharing behavior
/// that has not been verified in the deployed service.
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key, required this.userId});
  final String userId;

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  final ApiClient _api = ApiClient();
  static const FlutterSecureStorage _localStorage = FlutterSecureStorage();
  bool _exporting = false;

  @override
  void dispose() { _api.close(); super.dispose(); }

  Future<void> _exportData() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = await _api.get('/api/v1/patients/me/export');
      MedicationReminderService.configureUser(widget.userId);
      data['deviceLocalMedicationPlans'] = await MedicationReminderService.getPlans();
      data['deviceLocalMedicationDoseHistory'] = await MedicationReminderService.getDoseLog();
      // These drafts are stored locally and are deliberately scoped to the
      // authenticated account ID before being added to its export.
      const summaryFields = ['symptoms', 'duration', 'medicines', 'allergies', 'questions', 'notes'];
      const preparationTasks = ['old_reports', 'medicines', 'allergies', 'questions', 'documents', 'time'];
      final visitDraft = <String, String>{};
      final preparation = <String, bool>{};
      if (widget.userId.isNotEmpty) {
        for (final field in summaryFields) {
          visitDraft[field] = await _localStorage.read(
                key: 'visit_summary_${widget.userId}_$field',
              ) ?? '';
        }
        for (final task in preparationTasks) {
          preparation[task] = await _localStorage.read(
                key: 'visit_${widget.userId}_$task',
              ) == 'true';
        }
      }
      data['deviceLocalVisitSummaryDraft'] = visitDraft;
      data['deviceLocalVisitPreparationChecklist'] = preparation;
      final bytes = Uint8List.fromList(
        utf8.encode(const JsonEncoder.withIndent('  ').convert(data)),
      );
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'حفظ نسخة بياناتك الصحية',
        fileName: 'my-health-journey-data.json',
        type: FileType.custom,
        allowedExtensions: const ['json'],
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(savedPath == null
            ? 'تم إلغاء حفظ النسخة.'
            : 'تم حفظ نسخة بياناتك الصحية. احفظها في مكان آمن.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تعذر تصدير البيانات: $error'),
      ));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  static const sections = <(String, String)>[
    ('البيانات التي قد تعالجها الخدمة',
      'بيانات الحساب والتواصل ونوع الحساب، وبيانات الملف الشخصي والطبي، والحجوزات والمواعيد، والرسائل والمرفقات التي تختار إرسالها، وبيانات الطبيب المهنية والعيادة. وقد تُعالج بيانات الموقع عند استخدام ميزات تعتمد على الموقع وبموافقتك.'),
    ('لماذا نستخدم البيانات',
      'لتسجيل الدخول وإدارة الحساب، وعرض الأطباء والتخصصات، وتنظيم الحجوزات والدور، وتمكين التواصل بين المريض والطبيب، وعرض الملفات والوصفات والخدمات التي تطلبها.'),
    ('من يمكنه الاطلاع عليها',
      'تُستخدم صلاحيات الحساب لتقييد الوصول إلى البيانات بحسب الدور والعلاقة بالخدمة. قد يطّلع الطبيب أو العيادة المرتبطان بحجزك على المعلومات اللازمة لتقديم الخدمة. لا تضع معلومات لا ترغب بمشاركتها داخل المحادثات أو المرفقات.'),
    ('مكان المعالجة والتخزين',
      'يتواصل تطبيق Flutter مع واجهة طريق صحتي البرمجية المركزية. لا يَعِد هذا البيان بموقع جغرافي محدد للخوادم أو مدة احتفاظ محددة؛ يجب نشر هذه التفاصيل بعد اعتماد إعدادات الاستضافة والتخزين الفعلية.'),
    ('المشاركة والإعلانات',
      'لا ينبغي استخدام بياناتك لأغراض إعلانية. وقد تُعالج بيانات تقنية لازمة لتشغيل الخدمة وحمايتها. لا يعني ذلك أن التطبيق يشارك بياناتك مع جهات خارجية لأغراض التسويق.'),
    ('الاحتفاظ والحذف',
      'يمكنك طلب حذف حسابك من صفحة بياناتك الشخصية بعد تأكيد كلمة المرور. يؤدي ذلك إلى تعطيل تسجيل الدخول وحذف بيانات الملف الشخصي والعائلة والأدوية والملفات الطبية والمحادثات ورموز الأجهزة. تُحتفظ سجلات المواعيد والوصفات والملخصات الطبية وسجلات الدفع اللازمة لاستمرارية السجل أو الالتزامات المالية، مع استبدال هوية الحساب باسم «حساب محذوف» وإزالة بيانات التواصل من الحساب. لا يمكن التراجع عن العملية. إذا تعذر حذف ملف من خدمة التخزين، يتوقف الطلب ولا يُعطّل الحساب. إزالة التطبيق من الهاتف لا تحذف الحساب أو بيانات الخادم.'),
    ('أمان الحساب',
      'حافظ على سرية بيانات الدخول ورمز قفل التطبيق. لا تطلب منك خدمة الدعم إرسال كلمة المرور أو رموز التحقق. أبلغ فريق الدعم عند الاشتباه بوصول غير مصرح به.'),
    ('الأطفال',
      'يجب أن تُدار حسابات الأطفال وبياناتهم من ولي الأمر أو الشخص المخوّل، وفق المتطلبات القانونية المحلية.'),
    ('تنبيه طبي',
      'التطبيق أداة لتنظيم الخدمات والتواصل، وليس بديلاً عن الطبيب أو خدمات الإسعاف. في الحالات الطارئة توجّه إلى أقرب مركز إسعافي.'),
    ('التواصل بشأن الخصوصية',
      'يمكنك التواصل مع فريق طريق صحتي عبر قنوات الدعم الرسمية المنشورة داخل التطبيق عند توفرها لطلب الاستفسار عن بياناتك أو ممارسة حقوقك.'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('سياسة الخصوصية')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Icon(Icons.shield_outlined, size: 54, color: Color(0xff20c9ff)),
        const SizedBox(height: 12),
        Text('خصوصيتك مهمة', style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center),
        const SizedBox(height: 8),
        const Text('ملخص واضح لكيفية تعامل طريق صحتي مع المعلومات. هذه صفحة توضيحية داخل التطبيق وليست بديلاً عن سياسة قانونية معتمدة.',
          textAlign: TextAlign.center),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('نسخة من بياناتك', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              const SizedBox(height: 6),
              const Text('انسخ بيانات حسابك وملفك الصحي وأفراد العائلة والأدوية والمواعيد والوصفات وملخصات الزيارات والإشعارات والمحادثات ومعلومات الملفات والموافقات. تتضمن خطط الأدوية وسجل الجرعات والمسودات وقائمة الاستعداد للزيارة المحفوظة لهذا الحساب على الجهاز. لا تتضمن محتوى الملفات الطبية الثنائية.'),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _exporting ? null : _exportData,
                icon: _exporting
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.download_outlined),
                label: Text(_exporting ? 'جارٍ تجهيز النسخة...' : 'تصدير بياناتي وحفظ ملف JSON'),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 18),
        for (final section in sections)
          Card(
            child: ExpansionTile(
              initiallyExpanded: section.$1 == 'البيانات التي قد تعالجها الخدمة',
              title: Text(section.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Text(section.$2, style: const TextStyle(height: 1.6)),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
