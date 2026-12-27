import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/notifications/medication_reminder_service.dart';
import 'family_health_profile_page.dart';

class FamilyAndMedicationPage extends StatefulWidget {
  const FamilyAndMedicationPage({super.key, required this.userId});
  final String userId;
  @override
  State<FamilyAndMedicationPage> createState() => _FamilyAndMedicationPageState();
}

class _FamilyAndMedicationPageState extends State<FamilyAndMedicationPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final ApiClient api = ApiClient();
  late final TabController tabs = TabController(length: 2, vsync: this);
  final name = TextEditingController();
  final relation = TextEditingController();
  final medicine = TextEditingController();
  final dose = TextEditingController();
  final time = TextEditingController();
  DateTime? medicationEndDate;
  List<Map<String, dynamic>> familyMembers = [];
  String? medicationFamilyId;
  bool busy = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    MedicationReminderService.configureUser(widget.userId);
    WidgetsBinding.instance.addObserver(this);
    _loadFamily();
    _syncReminders();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tabs.dispose();
    name.dispose();
    relation.dispose();
    medicine.dispose();
    dose.dispose();
    time.dispose();
    api.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncReminders());
    }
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
    // Request device permissions before restoring migrated or newly saved local alarms.
    await MedicationReminderService.initialize();
    // Refresh the device timezone before rebuilding local wall-clock alarms after resume.
    // This does not require network access.
    await MedicationReminderService.refreshLocalTimezone();
    // Restore migrated Kotlin schedules even when Flutter has no local plan rows yet.
    await MedicationReminderService.restoreNativeAlarms();
    // Expire dated plans before restoring alarms; this also handles days spent offline.
    await MedicationReminderService.expirePlans();
    // Restore locally saved reminders first: this path never needs a network.
    final localPlans = await MedicationReminderService.getPlans();
    for (final plan in localPlans) {
      final id = plan['id'].toString();
      if (plan['active'] == true && plan['archived'] != true) {
        try {
          await MedicationReminderService.schedule(
            id: id,
            medicine: (plan['medicine'] ?? 'دواء').toString(),
            time: (plan['time'] ?? '08:00').toString(),
            times: MedicationReminderService.parseTimes(plan['times'] ?? plan['time']),
            dose: (plan['dose'] ?? '').toString(),
            endDate: plan['endDate']?.toString(),
          );
        } catch (_) {}
      }
    }
    // Optional import of account plans when online; local reminders remain usable offline.
    try {
      final remotePlans = await load('/api/v1/medication-plans');
      for (final plan in remotePlans) {
        final remoteId = plan['id'].toString();
        if (localPlans.any((item) => item['id'].toString() == remoteId || item['serverId']?.toString() == remoteId)) continue;
        final local = <String,dynamic>{
          ...plan,
          'id': plan['id'].toString(),
          'serverId': plan['id'].toString(),
        };
        await MedicationReminderService.savePlan(local);
        if (local['active'] == true && local['archived'] != true) {
          await MedicationReminderService.schedule(
            id: local['id'].toString(),
            medicine: (local['medicine'] ?? 'دواء').toString(),
            time: (local['time'] ?? '08:00').toString(),
            times: MedicationReminderService.parseTimes(local['times'] ?? local['time']),
            dose: (local['dose'] ?? '').toString(),
            endDate: local['endDate']?.toString(),
          );
        }
      }
    } catch (_) {
      // No connection is expected to be a valid operating mode.
    }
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


  Future<void> addMedication() async {
    final m = medicine.text.trim();
    final d = dose.text.trim();
    final t = time.text.trim();
    final times = MedicationReminderService.parseTimes(t);
    final enteredTimes = t.split(',').map((value) => value.trim()).where((value) => value.isNotEmpty).toList();
    if (m.isEmpty || d.isEmpty || t.isEmpty) {
      setState(() => message = 'أدخل اسم الدواء والجرعة والوقت.');
      return;
    }
    if (times.isEmpty || times.length != enteredTimes.length) {
      setState(() => message = 'اكتب الوقت بصيغة 08:30.');
      return;
    }
    setState(() { busy = true; message = ''; });
    final localId = 'local_${DateTime.now().microsecondsSinceEpoch}';
    final localPlan = <String,dynamic>{
      'id': localId,
      'medicine': m,
      'dose': d,
      'time': times.join(', '),
      'times': times,
      'endDate': medicationEndDate == null ? '' : medicationEndDate!.toIso8601String().substring(0, 10),
      'active': true,
      'archived': false,
      'familyMemberId': medicationFamilyId,
      'createdAt': DateTime.now().toIso8601String(),
    };
    try {
      // Save and schedule on-device before attempting any server request.
      await MedicationReminderService.savePlan(localPlan);
      await MedicationReminderService.schedule(id: localId, medicine: m, time: t, times: times, dose: d, endDate: localPlan['endDate']?.toString());
      medicine.clear();
      dose.clear();
      time.clear();
      medicationEndDate = null;
      if (mounted) {
        setState(() => message = 'تم حفظ الدواء والتنبيه على هذا الجهاز. يعملان بدون إنترنت.');
      }
      // Account synchronization runs in the background and never delays local reminders.
      unawaited(_syncPlanWithAccount(localPlan));
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر ضبط المنبّه. فعّل الإشعارات وصلاحية المنبّهات الدقيقة من إعدادات الجهاز.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _syncPlanWithAccount(Map<String,dynamic> localPlan) async {
    try {
      final response = await api.post('/api/v1/medication-plans', body: {
        'medicine': localPlan['medicine'],
        'dose': localPlan['dose'],
        'time': localPlan['time'],
        if ((localPlan['endDate'] ?? '').toString().isNotEmpty) 'endDate': localPlan['endDate'],
        if (localPlan['familyMemberId'] != null)
          'familyMemberId': localPlan['familyMemberId'],
      });
      final item = response['item'];
      if (item is Map && item['id'] != null) {
        await MedicationReminderService.savePlan({
          ...localPlan,
          'serverId': item['id'].toString(),
          'endDate': item['endDate'] ?? localPlan['endDate'],
        });
        if (mounted) {
          setState(() => message = 'تم حفظ التنبيه محلياً ومزامنة الخطة مع الحساب.');
        }
      }
    } catch (_) {
      // The local plan remains saved and scheduled without an internet connection.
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
      final plans = await MedicationReminderService.getPlans();
      Map<String,dynamic>? existing;
      for (final plan in plans) {
        if (plan['id'].toString() == id) { existing = plan; break; }
      }
      await MedicationReminderService.savePlan({
        if (existing != null) ...existing,
        'id': id,
        'active': active,
        'archived': archived,
        'medicine': medicineName.isNotEmpty ? medicineName : (existing?['medicine'] ?? 'دواء'),
        'time': reminderTime.isNotEmpty ? reminderTime : (existing?['time'] ?? '08:00'),
      });
      if (active && !archived) {
        await MedicationReminderService.schedule(id: id, medicine: medicineName, time: reminderTime, times: MedicationReminderService.parseTimes(existing?['times'] ?? reminderTime), dose: (existing?['dose'] ?? '').toString(), endDate: existing?['endDate']?.toString());
      } else {
        await MedicationReminderService.cancel(id);
      }
      // Best-effort account sync; local state has already been updated.
      try {
        await api.patch('/api/v1/medication-plans/${existing?['serverId'] ?? id}', body: {
          'active': active,
          'archived': archived,
        });
      } catch (_) {}
      if (mounted) setState(() => message = 'تم تحديث الخطة والتنبيه على الجهاز.');
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر تحديث التنبيه المحلي.');
    }
  }

  Future<void> editFamily(Map<String,dynamic> member) async {
    final memberName=TextEditingController(text:(member['name']??'').toString());
    final memberRelation=TextEditingController(text:(member['relation']??'').toString());
    try {
      final result=await showDialog<bool>(
        context:context,
        builder:(dialogContext)=>AlertDialog(
          title:const Text('تعديل فرد العائلة'),
          content:Column(mainAxisSize:MainAxisSize.min,children:[
            TextField(controller:memberName,maxLength:100,decoration:const InputDecoration(labelText:'الاسم')),
            TextField(controller:memberRelation,maxLength:40,decoration:const InputDecoration(labelText:'صلة القرابة')),
          ]),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(dialogContext,false),child:const Text('إلغاء')),
            FilledButton(onPressed:()=>Navigator.pop(dialogContext,true),child:const Text('حفظ')),
          ],
        ),
      );
      if(result!=true)return;
      if(memberName.text.trim().isEmpty||memberRelation.text.trim().isEmpty){
        if(mounted)setState(()=>message='الاسم وصلة القرابة مطلوبان.');
        return;
      }
      setState(()=>busy=true);
      await api.put('/api/v1/family-members/${member['id']}',body:{
        'name':memberName.text.trim(),
        'relation':memberRelation.text.trim(),
      });
      await _loadFamily();
      if(mounted)setState(()=>message='تم تحديث بيانات فرد العائلة.');
    } on ApiException catch(e) {
      if(mounted)setState(()=>message=e.message);
    } catch(_) {
      if(mounted)setState(()=>message='تعذر تعديل بيانات فرد العائلة.');
    } finally {
      if(mounted)setState(()=>busy=false);
      memberName.dispose();
      memberRelation.dispose();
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
            trailing: Wrap(spacing:2,children:[
              IconButton(
                tooltip:'تعديل',
                icon:const Icon(Icons.edit_outlined),
                onPressed:busy?null:()=>editFamily(member),
              ),
              IconButton(
                tooltip:'حذف',
                icon:const Icon(Icons.delete_outline),
                onPressed:busy?null:()=>deleteFamily(id),
              ),
            ]),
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
    TextField(controller: time, decoration: const InputDecoration(labelText: 'أوقات التناول (مثال 08:00, 14:00, 20:00)')),
    const SizedBox(height: 8),
    OutlinedButton.icon(
      onPressed: busy ? null : () async {
        final selected = await showDatePicker(context: context, initialDate: medicationEndDate ?? DateTime.now().add(const Duration(days: 30)), firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
        if (selected != null && mounted) setState(() => medicationEndDate = selected);
      },
      icon: const Icon(Icons.event),
      label: Text(medicationEndDate == null ? 'تاريخ انتهاء الخطة (اختياري)' : 'تنتهي في ${medicationEndDate!.year}-${medicationEndDate!.month.toString().padLeft(2,'0')}-${medicationEndDate!.day.toString().padLeft(2,'0')}'),
    ),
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
    const Text('تُحفظ خطط الأدوية والتنبيهات على هذا الجهاز وتعمل بدون إنترنت عند تفعيل الإشعارات وصلاحية المنبّهات الدقيقة. مزامنة الحساب اختيارية عند توفر الاتصال. التذكير لا يغني عن اتباع وصف الطبيب.'),
    const Divider(height: 28),
    FutureBuilder<List<Map<String, dynamic>>>(
      future: MedicationReminderService.getPlans(),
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
            subtitle: Text('${plan['dose'] ?? ''} • $reminderTime${(plan['endDate'] ?? '').toString().isNotEmpty ? ' • حتى ${plan['endDate']}' : ''}${owner.isNotEmpty ? ' • $owner' : ''}${archived ? ' • مؤرشف' : ''}'),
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
    const Divider(height: 32),
    const Text('سجل الجرعات والتنبيهات', style: TextStyle(fontWeight: FontWeight.bold)),
    FutureBuilder<List<Map<String, dynamic>>>(
      future: MedicationReminderService.getDoseLog(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('تعذر تحميل سجل الجرعات.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final entries = snapshot.data!.take(20).toList();
        if (entries.isEmpty) return const Text('لا توجد إجراءات مسجلة بعد.');
        return Column(children: entries.map((entry) {
          final taken = entry['action'] == 'taken';
          final at = DateTime.tryParse((entry['at'] ?? '').toString());
          return ListTile(
            dense: true,
            leading: Icon(taken ? Icons.check_circle_outline : Icons.snooze, color: taken ? Colors.green : Colors.orange),
            title: Text((entry['medicine'] ?? 'دواء').toString()),
            subtitle: Text('${entry['dose'] ?? ''} • ${entry['time'] ?? ''} • ${at?.toLocal().toString().substring(0, 16) ?? ''}'),
            trailing: Text(taken ? 'تم تناولها' : 'تأجيل'),
          );
        }).toList());
      },
    ),
  ]);
}
