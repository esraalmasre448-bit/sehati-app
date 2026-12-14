import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class DoctorDashboardPage extends StatelessWidget {
  const DoctorDashboardPage({super.key, required this.onLogout});
  final Future<void> Function() onLogout;
  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final db = FirebaseFirestore.instance;
    final query = db.collection('appointments').where('doctorId', isEqualTo: uid).limit(300);
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الطبيب'),
        actions: [IconButton(onPressed: onLogout, icon: const Icon(Icons.logout), tooltip: 'تسجيل الخروج')],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('تعذر تحميل المواعيد. تأكد من اعتماد حساب الطبيب وفعالية الاشتراك والصلاحيات.')));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = [...snap.data!.docs]..sort((a,b) => (b.data()['date'] ?? '').toString().compareTo((a.data()['date'] ?? '').toString()));
          final pending = docs.where((d) => d.data()['status'] == 'PENDING').length;
          final confirmed = docs.where((d) => d.data()['status'] == 'CONFIRMED').length;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('إدارة مواعيد المرضى', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _metric('بانتظار الموافقة', pending.toString())),
              const SizedBox(width: 8),
              Expanded(child: _metric('مؤكدة', confirmed.toString())),
              const SizedBox(width: 8),
              Expanded(child: _metric('الإجمالي', docs.length.toString())),
            ]),
            const SizedBox(height: 18),
            if (docs.isEmpty) const Text('لا توجد مواعيد حالياً.'),
            ...docs.map((doc) {
              final a = doc.data();
              final status = (a['status'] ?? '').toString();
              return Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((a['patientName'] ?? 'مريض').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${a['date'] ?? ''} • ${a['time'] ?? ''} • الدور ${a['number'] ?? '-'}'),
                if ((a['note'] ?? '').toString().isNotEmpty) Text('ملاحظة: ${a['note']}'),
                Text('الحالة: $status'),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  if (status == 'PENDING') FilledButton(onPressed: () => _change(context, doc.reference, 'CONFIRMED'), child: const Text('تأكيد')),
                  if (status == 'PENDING' || status == 'CONFIRMED') OutlinedButton(onPressed: () => _change(context, doc.reference, 'CANCELLED'), child: const Text('إلغاء')),
                  if (status == 'CONFIRMED') FilledButton.tonal(onPressed: () => _change(context, doc.reference, 'DONE'), child: const Text('إنهاء الزيارة')),
                ]),
              ])));
            }),
          ]);
        },
      ),
    );
  }

  static Widget _metric(String label, String value) => Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
    Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
    Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11)),
  ])));

  static Future<void> _change(BuildContext context, DocumentReference<Map<String, dynamic>> ref, String status) async {
    try {
      await ref.update({'status': status});
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث حالة الموعد.')));
    } catch (_) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر التحديث. قد يكون الحساب غير معتمد أو الاشتراك غير فعال.')));
    }
  }
}
