import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VisitSummaryPage extends StatefulWidget {
  const VisitSummaryPage({super.key, required this.userId});
  final String userId;

  @override
  State<VisitSummaryPage> createState() => _VisitSummaryPageState();
}

class _VisitSummaryPageState extends State<VisitSummaryPage> {
  static const storage = FlutterSecureStorage();
  static const draftFields = ['symptoms','duration','medicines','allergies','questions','notes'];
  bool draftLoading = true;
  bool draftSaving = false;
  Timer? _saveDebounce;
  final symptoms = TextEditingController();
  final duration = TextEditingController();
  final medicines = TextEditingController();
  final allergies = TextEditingController();
  final questions = TextEditingController();
  final notes = TextEditingController();

  String keyFor(String field) => 'visit_summary_${widget.userId}_$field';

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    final controllers = [symptoms, duration, medicines, allergies, questions, notes];
    for (var i = 0; i < controllers.length; i++) {
      final value = await storage.read(key: keyFor(draftFields[i]));
      if (!mounted) return;
      controllers[i].text = value ?? '';
    }
    if (mounted) setState(() => draftLoading = false);
  }

  void _queueSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 350), () { _saveDraft(); });
  }

  Future<void> _saveDraft() async {
    if (draftLoading || !mounted) return;
    setState(() => draftSaving = true);
    final controllers = [symptoms, duration, medicines, allergies, questions, notes];
    for (var i = 0; i < controllers.length; i++) {
      await storage.write(key: keyFor(draftFields[i]), value: controllers[i].text);
    }
    if (mounted) setState(() => draftSaving = false);
  }

  Future<void> _clearDraft() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح المسودة؟'),
        content: const Text('سيتم حذف المعلومات المحفوظة محلياً لهذا الحساب من هذا الجهاز.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('مسح')),
        ],
      ),
    );
    if (confirm != true) return;
    _saveDebounce?.cancel();
    final controllers = [symptoms, duration, medicines, allergies, questions, notes];
    for (var i = 0; i < controllers.length; i++) {
      controllers[i].clear();
      await storage.delete(key: keyFor(draftFields[i]));
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    for (final controller in [
      symptoms, duration, medicines, allergies, questions, notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String buildSummary() => [
    'ملخص المريض قبل الزيارة',
    'الأعراض: ${symptoms.text.trim().isEmpty ? "لم يُذكر" : symptoms.text.trim()}',
    'منذ متى: ${duration.text.trim().isEmpty ? "لم يُذكر" : duration.text.trim()}',
    'الأدوية الحالية: ${medicines.text.trim().isEmpty ? "لم يُذكر" : medicines.text.trim()}',
    'الحساسيات: ${allergies.text.trim().isEmpty ? "لم تُذكر" : allergies.text.trim()}',
    'أسئلة للطبيب: ${questions.text.trim().isEmpty ? "لا يوجد" : questions.text.trim()}',
    'ملاحظات إضافية: ${notes.text.trim().isEmpty ? "لا يوجد" : notes.text.trim()}',
  ].join('\n');

  Widget field(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        onChanged: (_) => _queueSave(),
        minLines: 2,
        maxLines: 5,
        textAlign: TextAlign.right,
        decoration: InputDecoration(
          labelText: label,
          alignLabelWithHint: true,
        ),
      ),
    );
  }

  Future<void> previewAndCopy() async {
    final summary = buildSummary();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('مراجعة الملخص'),
        content: SingleChildScrollView(child: SelectableText(summary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('رجوع للتعديل'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: summary));
              if (!mounted) return;
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('تم نسخ الملخص. يمكنك لصقه وإرساله بنفسك.'),
                ),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('نسخ الملخص'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ملخص قبل زيارة الطبيب')),
      body: draftLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'اكتب المعلومات التي تريد تذكّرها أثناء المقابلة. '
            'لا يُرسل هذا النموذج تلقائياً إلى أي جهة.',
          ),
          const SizedBox(height: 8),
          Row(children:[
            Icon(draftSaving ? Icons.sync : Icons.lock_outline, size:16),
            const SizedBox(width:6),
            Text(draftSaving ? 'جارٍ حفظ المسودة...' : 'تُحفظ المسودة محلياً بشكل آمن لهذا الحساب.'),
            const Spacer(),
            TextButton(onPressed:_clearDraft,child:const Text('مسح المسودة')),
          ]),
          const SizedBox(height: 10),
          field('ما الأعراض التي تريد مناقشتها؟', symptoms),
          field('منذ متى بدأت؟', duration),
          field('الأدوية الحالية والجرعات إن عُرفت', medicines),
          field('الحساسيات أو التفاعلات السابقة', allergies),
          field('أسئلة تريد طرحها على الطبيب', questions),
          field('ملاحظات إضافية', notes),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: previewAndCopy,
            icon: const Icon(Icons.share_outlined),
            label: const Text('مراجعة ونسخ الملخص لمشاركته'),
          ),
          const SizedBox(height: 12),
          const Text(
            'راجع المعلومات قبل مشاركتها. أنت من يقرر متى ومع من تشاركها. '
            'لا تستخدم هذا الملخص للطوارئ أو لتأخير طلب الرعاية.',
            style: TextStyle(color: Colors.blueGrey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
