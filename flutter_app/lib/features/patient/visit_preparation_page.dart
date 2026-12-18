import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class VisitPreparationPage extends StatefulWidget {
  const VisitPreparationPage({super.key, required this.userId});
  final String userId;

  @override
  State<VisitPreparationPage> createState() => _VisitPreparationPageState();
}

class _VisitPreparationPageState extends State<VisitPreparationPage> {
  static const storage = FlutterSecureStorage();
  static const tasks = [
    ('old_reports', 'جهّز التحاليل والصور القديمة',
      'أحضر التقارير أو الصور المرتبطة بسبب الزيارة'),
    ('medicines', 'اكتب أسماء أدويتك الحالية',
      'اذكر الجرعات إن كنت تعرفها، ولا توقف دواء من نفسك'),
    ('allergies', 'تذكّر الحساسية والأدوية التي سببت لك مشكلة',
      'أخبر الطبيب عن أي حساسية معروفة'),
    ('questions', 'حضّر الأسئلة التي تريد طرحها',
      'دوّن الأعراض ومتى بدأت وما الذي يزيدها أو يخففها'),
    ('documents', 'تأكد من وجود أوراقك اللازمة',
      'بطاقة الهوية وأي إحالة أو مستند طلبته العيادة'),
    ('time', 'تأكد من موعدك وطريق الوصول',
      'راجع حالة الموعد وموقع العيادة قبل الانطلاق'),
  ];

  final checked = <String, bool>{};
  bool loading = true;
  bool saving = false;

  String keyFor(String id) => 'visit_${widget.userId}_$id';

  @override
  void initState() {
    super.initState();
    loadTasks();
  }

  Future<void> loadTasks() async {
    for (final task in tasks) {
      checked[task.$1] = await storage.read(key: keyFor(task.$1)) == 'true';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> updateTask(String id, bool value) async {
    setState(() {
      checked[id] = value;
      saving = true;
    });
    await storage.write(key: keyFor(id), value: value.toString());
    if (mounted) setState(() => saving = false);
  }

  Future<void> resetTasks() async {
    setState(() => saving = true);
    for (final task in tasks) {
      await storage.delete(key: keyFor(task.$1));
    }
    if (mounted) {
      setState(() {
        for (final task in tasks) {
          checked[task.$1] = false;
        }
        saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = checked.values.where((v) => v).length;

    return Scaffold(
      appBar: AppBar(title: const Text('الاستعداد للزيارة')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('قائمة تجهيز بسيطة قبل الموعد',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        const Text(
                          'علّم ما أنجزته. تُحفظ اختياراتك على هذا الهاتف فقط.',
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: done / tasks.length,
                        ),
                        const SizedBox(height: 8),
                        Text('$done من ${tasks.length} خطوات مكتملة'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final task in tasks)
                  Card(
                    child: CheckboxListTile(
                      value: checked[task.$1] ?? false,
                      onChanged: saving
                          ? null
                          : (value) => updateTask(task.$1, value ?? false),
                      title: Text(task.$2),
                      subtitle: Text(task.$3),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: saving ? null : resetTasks,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('إعادة ضبط القائمة'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'هذه القائمة للتنظيم والتذكير فقط، ولا تُعدّ تشخيصاً أو بديلاً عن تعليمات الطبيب.',
                  style: TextStyle(color: Colors.blueGrey, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
