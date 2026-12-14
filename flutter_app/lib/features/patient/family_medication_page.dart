import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/notifications/medication_reminder_service.dart';
import 'family_health_profile_page.dart';

class FamilyAndMedicationPage extends StatefulWidget {
  const FamilyAndMedicationPage({super.key});
  @override
  State<FamilyAndMedicationPage> createState() => _FamilyAndMedicationPageState();
}

class _FamilyAndMedicationPageState extends State<FamilyAndMedicationPage>
    with SingleTickerProviderStateMixin {
  final ApiClient api = ApiClient();
  late final TabController tabs = TabController(length: 2, vsync: this);
  final name = TextEditingController();
  final relation = TextEditingController();
  final medicine = TextEditingController();
  final dose = TextEditingController();
  final time = TextEditingController();
  List<Map<String, dynamic>> familyMembers = [];
  String? medicationFamilyId;
  bool busy = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    _loadFamily();
    _syncReminders();
  }

  @override
  void dispose() {
    tabs.dispose();
    name.dispose();
    relation.dispose();
    medicine.dispose();
    dose.dispose();
    time.dispose();
    api.close();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> load(String path) async {
    final result = await api.get(path);
    final value = result['items'];
    if (value is! List) return <Map<String, dynamic>>[];
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _loadFamily() async {
    try {
      familyMembers = await load('/api/v1/family-members');
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _syncReminders() async {
    try {
      final plans = await load('/api/v1/medication-plans');
      for (final plan in plans) {
        if (plan['active'] == true && plan['archived'] != true) {
          try {
            await MedicationReminderService.schedule(
              id: plan['id'].toString(),
              medicine: (plan['medicine'] ?? 'دواء').toString(),
              time: (plan['time'] ?? '08:00').toString(),
            );
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  Future<void> addFamily() async {
    if (name.text.trim().isEmpty || relation.text.trim().isEmpty) {
      setState(() => message = 'اكتب الاسم وصلة القرابة.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await api.post('/api/v1/family-members', body: {
        'name': name.text.trim(),
        'relation': relation.text.trim(),
      });
      name.clear();
      relation.clear();
      await _loadFamily();
      if (mounted) setState(() => message = 'تمت إضافة فرد العائلة.');
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذرت الإضافة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool _validTime(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return false;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    return hour != null && minute != null &&
        hour >= 0 && hour <= 23 && minute >= 0 && minute <= 59;
  }

  Future<void> addMedication() async {
    final m = medicine.text.trim();
    final d = dose.text.trim();
    final t = time.text.trim();
    if (m.isEmpty || d.isEmpty || t.isEmpty) {
      setState(() => message = 'أدخل اسم الدواء والجرعة والوقت.');
      return;
    }
    if (!_validTime(t)) {
      setState(() => message = 'اكتب الوقت بصيغة 08:30.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      final response = await api.post('/api/v1/medication-plans', body: {
        'medicine': m,
        'dose': d,
        'time': t,
        if (medicationFamilyId != null) 'familyMemberId': medicationFamilyId,
      });
      medicine.clear();
      dose.clear();
      time.clear();
      final item = response['item'];
      var resultMessage = 'تم حفظ خطة الدواء.';
      if (item is Map && item['id'] != null) {
        try {
          await MedicationReminderService.schedule(
            id: item['id'].toString(),
            medicine: m,
            time: t,
          );
        } catch (_) {
          resultMessage = 'تم حفظ الخطة، لكن تعذر تفعيل التنبيه. تحقق من أذونات الإشعارات.';
        }
      }
      if (mounted) setState(() => message = resultMessage);
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر حفظ الخطة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> setMedicationState(
    String id,
    bool active,
    bool archived, {
    String medicineName = '',
    String reminderTime = '',
  }) async {
    try {
      await api.patch('/api/v1/medication-plans/$id', body: {
        'active': active,
        'archived': archived,
      });
      if (active && !archived) {
        await MedicationReminderService.schedule(
          id: id,
          medicine: medicineName,
          time: reminderTime,
        );
      } else {
        await MedicationReminderService.cancel(id);
      }
      if (mounted) setState(() => message = 'تم تحديث الخطة والتنبيه.');
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر تحديث حالة الدواء.');
    }
  }

  Future<void> deleteFamily(String id) async {
    try {
      await api.delete('/api/v1/family-members/$id');
      await _loadFamily();
      if (mounted) setState(() => message = 'تم حذف فرد العائلة.');
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر حذف الملف.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('العائلة والأدوية'),
      bottom: TabBar(controller: tabs, tabs: const [
        Tab(icon: Icon(Icons.family_restroom), text: 'العائلة'),
        Tab(icon: Icon(Icons.medication_outlined), text: 'أدويتي'),
      ]),
    ),
    body: Column(children: [
      if (message.isNotEmpty) Padding(
        padding: const EdgeInsets.all(8),
        child: Text(message),
      ),
      Expanded(child: TabBarView(controller: tabs, children: [
        _familyTab(),
        _medicationTab(),
      ])),
    ]),
  );

  Widget _familyTab() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('أضف أفراد العائلة لإدارة بياناتهم الصحية.'),
    const SizedBox(height: 12),
    TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم فرد العائلة')),
    const SizedBox(height: 8),
    TextField(controller: relation, decoration: const InputDecoration(labelText: 'صلة القرابة')),
    const SizedBox(height: 8),
    FilledButton(onPressed: busy ? null : addFamily, child: const Text('إضافة فرد')),
    const Divider(height: 28),
    FutureBuilder<List<Map<String, dynamic>>>(
      future: load('/api/v1/family-members'),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('تعذر تحميل أفراد العائلة.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const Text('لم تضف أفراداً بعد.');
        return Column(children: snapshot.data!.map((member) {
          final id = member['id'].toString();
          final memberName = (member['name'] ?? '').toString();
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(memberName),
            subtitle: Text((member['relation'] ?? '').toString()),
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => FamilyHealthProfilePage(
                familyMemberId: id,
                name: memberName,
              ),
            )),
            trailing: IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => deleteFamily(id),
            ),
          ));
        }).toList());
      },
    ),
  ]);

  Widget _medicationTab() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('سجّل خطة الدواء كما وصفها الطبيب. لا تغيّر الجرعة أو توقيت الدواء دون الرجوع للطبيب أو الصيدلي.'),
    const SizedBox(height: 12),
    TextField(controller: medicine, decoration: const InputDecoration(labelText: 'اسم الدواء')),
    const SizedBox(height: 8),
    TextField(controller: dose, decoration: const InputDecoration(labelText: 'الجرعة')),
    const SizedBox(height: 8),
    TextField(controller: time, decoration: const InputDecoration(labelText: 'وقت التناول (مثال 08:00)')),
    const SizedBox(height: 8),
    DropdownButtonFormField<String?>(
      initialValue: medicationFamilyId,
      decoration: const InputDecoration(labelText: 'لمن هذه الخطة؟'),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('لي أنا')),
        ...familyMembers.map((member) => DropdownMenuItem<String?>(
          value: member['id'].toString(),
          child: Text((member['name'] ?? 'فرد العائلة').toString()),
        )),
      ],
      onChanged: busy ? null : (value) => setState(() => medicationFamilyId = value),
    ),
    const SizedBox(height: 8),
    FilledButton(onPressed: busy ? null : addMedication, child: const Text('حفظ خطة الدواء')),
    const SizedBox(height: 8),
    const Text('يُجدول التطبيق تذكيراً يومياً على هذا الجهاز عند تفعيل الخطة والسماح بالإشعارات. التذكير المحلي لا يغني عن اتباع وصف الطبيب.'),
    const Divider(height: 28),
    FutureBuilder<List<Map<String, dynamic>>>(
      future: load('/api/v1/medication-plans'),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('تعذر تحميل خطط الأدوية.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const Text('لا توجد خطط أدوية محفوظة.');
        return Column(children: snapshot.data!.map((plan) {
          final id = plan['id'].toString();
          final archived = plan['archived'] == true;
          final active = plan['active'] == true;
          final medicineName = (plan['medicine'] ?? 'دواء').toString();
          final reminderTime = (plan['time'] ?? '08:00').toString();
          final owner = (plan['familyMemberName'] ?? '').toString();
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.medication)),
            title: Text(medicineName),
            subtitle: Text('${plan['dose'] ?? ''} • $reminderTime${owner.isNotEmpty ? ' • $owner' : ''}${archived ? ' • مؤرشف' : ''}'),
            trailing: archived
              ? const Icon(Icons.archive_outlined)
              : Switch(
                  value: active,
                  onChanged: (value) => setMedicationState(
                    id, value, false,
                    medicineName: medicineName,
                    reminderTime: reminderTime,
                  ),
                ),
            onLongPress: archived ? null : () => setMedicationState(
              id, false, true,
              medicineName: medicineName,
              reminderTime: reminderTime,
            ),
          ));
        }).toList());
      },
    ),
  ]);
}
