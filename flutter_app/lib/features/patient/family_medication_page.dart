import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Family and medication records follow the existing Firestore rules.
/// Medication entries are plans only; this screen does not claim to schedule
/// operating-system alarms or send notifications.
class FamilyAndMedicationPage extends StatefulWidget {
  const FamilyAndMedicationPage({super.key});
  @override
  State<FamilyAndMedicationPage> createState() => _FamilyAndMedicationPageState();
}

class _FamilyAndMedicationPageState extends State<FamilyAndMedicationPage>
    with SingleTickerProviderStateMixin {
  late final TabController tabs = TabController(length: 2, vsync: this);
  final name = TextEditingController();
  final relation = TextEditingController();
  final medicine = TextEditingController();
  final dose = TextEditingController();
  final time = TextEditingController();
  bool busy = false;
  String message = '';
  String get uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  CollectionReference<Map<String, dynamic>> get family => FirebaseFirestore.instance
      .collection('familyProfiles').doc(uid).collection('members');
  CollectionReference<Map<String, dynamic>> get medications => FirebaseFirestore.instance
      .collection('medicationReminders').doc(uid).collection('items');

  @override
  void dispose() {
    tabs.dispose();
    name.dispose(); relation.dispose(); medicine.dispose(); dose.dispose(); time.dispose();
    super.dispose();
  }

  Future<void> addFamily() async {
    if (name.text.trim().isEmpty || relation.text.trim().isEmpty) {
      setState(() => message = 'اكتب الاسم وصلة القرابة.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await family.add({
        'name': name.text.trim().substring(0, name.text.trim().length > 100 ? 100 : name.text.trim().length),
        'relation': relation.text.trim().substring(0, relation.text.trim().length > 40 ? 40 : relation.text.trim().length),
        'createdAt': FieldValue.serverTimestamp(),
      });
      name.clear(); relation.clear();
      setState(() => message = 'تمت إضافة فرد العائلة.');
    } catch (_) {
      setState(() => message = 'تعذرت الإضافة. تأكد أن الحساب من نوع مريض.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> addMedication() async {
    final m = medicine.text.trim(), d = dose.text.trim(), t = time.text.trim();
    if (m.isEmpty || d.isEmpty || t.isEmpty) {
      setState(() => message = 'أدخل اسم الدواء والجرعة والوقت.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await medications.add({
        'medicine': m.substring(0, m.length > 100 ? 100 : m.length),
        'dose': d.substring(0, d.length > 80 ? 80 : d.length),
        'time': t.substring(0, t.length > 40 ? 40 : t.length),
        'active': true,
        'archived': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      medicine.clear(); dose.clear(); time.clear();
      setState(() => message = 'تم حفظ خطة الدواء.');
    } catch (_) {
      setState(() => message = 'تعذر الحفظ. تحقق من صلاحيات الحساب والإنترنت.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> setMedicationState(String id, bool active, bool archived) async {
    try {
      await medications.doc(id).update({
        'active': active,
        'archived': archived,
        'archivedAt': archived ? FieldValue.serverTimestamp() : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر تحديث حالة الدواء.');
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
      if (message.isNotEmpty)
        Padding(padding: const EdgeInsets.all(8), child: Text(message)),
      Expanded(child: TabBarView(controller: tabs, children: [
        _familyTab(), _medicationTab(),
      ])),
    ]),
  );

  Widget _familyTab() => ListView(padding: const EdgeInsets.all(16), children: [
    const Text('أضف أفراد العائلة لإدارة بياناتهم التعريفية ضمن حسابك.'),
    const SizedBox(height: 12),
    TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم فرد العائلة')),
    const SizedBox(height: 8),
    TextField(controller: relation, decoration: const InputDecoration(labelText: 'صلة القرابة')),
    const SizedBox(height: 8),
    FilledButton(onPressed: busy ? null : addFamily, child: const Text('إضافة فرد')),
    const Divider(height: 28),
    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: family.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return const Text('تعذر تحميل أفراد العائلة.');
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Text('لم تضف أفراداً بعد.');
        return Column(children: snap.data!.docs.map((doc) {
          final d = doc.data();
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text((d['name'] ?? '').toString()),
            subtitle: Text((d['relation'] ?? '').toString()),
            trailing: IconButton(
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                try { await family.doc(doc.id).delete(); }
                catch (_) { if (mounted) setState(() => message = 'تعذر حذف الملف.'); }
              },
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
    FilledButton(onPressed: busy ? null : addMedication, child: const Text('حفظ خطة الدواء')),
    const SizedBox(height: 8),
    const Text('تنبيه: حفظ الخطة لا يعني أن منبهاً أو إشعاراً قد تم جدولته على الجهاز.'),
    const Divider(height: 28),
    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: medications.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return const Text('تعذر تحميل خطط الأدوية.');
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        if (snap.data!.docs.isEmpty) return const Text('لا توجد خطط أدوية محفوظة.');
        return Column(children: snap.data!.docs.map((doc) {
          final d = doc.data();
          final active = d['active'] == true;
          final archived = d['archived'] == true;
          return Card(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.medication)),
            title: Text((d['medicine'] ?? 'دواء').toString()),
            subtitle: Text('${d['dose'] ?? ''} • ${d['time'] ?? ''}${archived ? ' • مؤرشف' : ''}'),
            trailing: archived ? const Icon(Icons.archive_outlined) : Switch(
              value: active,
              onChanged: (v) => setMedicationState(doc.id, v, false),
            ),
            onLongPress: archived ? null : () => setMedicationState(doc.id, false, true),
          ));
        }).toList());
      },
    ),
  ]);
}
