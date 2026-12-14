import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AppointmentBookingPage extends StatefulWidget {
  const AppointmentBookingPage({super.key, required this.doctor});
  final Map<String, dynamic> doctor;
  @override
  State<AppointmentBookingPage> createState() => _AppointmentBookingPageState();
}

class _AppointmentBookingPageState extends State<AppointmentBookingPage> {
  DateTime selected = DateTime.now();
  final note = TextEditingController();
  bool busy = false;
  String result = '';
  String visitType = 'CONSULTATION';

  @override
  void dispose() { note.dispose(); super.dispose(); }

  Future<void> book() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) { setState(() => result = 'سجّل الدخول أولاً.'); return; }
    setState(() { busy = true; result = ''; });
    try {
      final token = await user.getIdToken();
      final now = DateTime.now();
      final date = '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
      final response = await http.post(
        Uri.parse('https://europe-west1-sehati-92e5e.cloudfunctions.net/sehatiApi/book-appointment'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({
          'doctorId': (widget.doctor['uid'] ?? '').toString(),
          'date': date,
          'visitType': visitType,
          'note': note.text.trim(),
          'isToday': selected.year == now.year && selected.month == now.month && selected.day == now.day,
          'nowMinutes': now.hour * 60 + now.minute,
        }),
      ).timeout(const Duration(seconds: 25));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final status = (data['status'] ?? '').toString();
      final messages = {
        'OK': 'تم إرسال طلب الحجز. رقم دورك: ${data['number'] ?? '-'}، الساعة: ${data['time'] ?? '-'}',
        'EXIST': 'لديك حجز مؤكد مسبقاً. رقم الدور: ${data['number'] ?? '-'}',
        'PENDING_EXIST': 'لديك طلب حجز قيد المراجعة. رقم الدور: ${data['number'] ?? '-'}',
        'LEGACY_EXIST': 'يوجد حجز سابق لهذا اليوم.',
        'DOCTOR_UNAVAILABLE': 'الطبيب غير متاح للحجز حالياً.',
        'DAY_OFF': 'الطبيب لا يستقبل في هذا اليوم.',
        'CAPACITY': 'اكتمل عدد المراجعين لهذا اليوم.',
        'FULL': 'لا توجد مواعيد متاحة في هذا اليوم.',
        'FORBIDDEN': 'هذا الحساب غير مخوّل لإجراء الحجز.',
      };
      if (!mounted) return;
      setState(() => result = messages[status] ?? 'تعذر إتمام الحجز (${data['error'] ?? status}).');
    } catch (_) {
      if (mounted) setState(() => result = 'تعذر الاتصال بخدمة الحجز. حاول لاحقاً.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حجز موعد')),
    body: ListView(padding: const EdgeInsets.all(18), children: [
      Text((widget.doctor['name'] ?? 'الطبيب').toString(), style: Theme.of(context).textTheme.titleLarge),
      Text('${widget.doctor['specialty'] ?? ''} • ${widget.doctor['city'] ?? ''}'),
      const SizedBox(height: 18),
      const Text('اختر تاريخ الزيارة'),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: busy ? null : () async {
          final today = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: selected.isBefore(DateTime(today.year, today.month, today.day)) ? today : selected,
            firstDate: DateTime(today.year, today.month, today.day),
            lastDate: DateTime(today.year + 1, today.month, today.day),
            locale: const Locale('ar'),
          );
          if (picked != null) setState(() => selected = picked);
        },
        icon: const Icon(Icons.calendar_month),
        label: Text('${selected.day}/${selected.month}/${selected.year}'),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        value: visitType,
        decoration: const InputDecoration(labelText: 'نوع الزيارة'),
        items: const [
          DropdownMenuItem(value: 'CONSULTATION', child: Text('استشارة')),
          DropdownMenuItem(value: 'FOLLOW_UP', child: Text('متابعة')),
        ],
        onChanged: busy ? null : (v) => setState(() => visitType = v ?? 'CONSULTATION'),
      ),
      const SizedBox(height: 12),
      TextField(controller: note, maxLines: 3, maxLength: 300, decoration: const InputDecoration(labelText: 'ملاحظة للطبيب (اختياري)')),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: busy ? null : book, icon: const Icon(Icons.event_available), label: Text(busy ? 'جارٍ إرسال الطلب...' : 'إرسال طلب الحجز')),
      if (result.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 16), child: Text(result, style: const TextStyle(fontWeight: FontWeight.w600))),
      const SizedBox(height: 10),
      const Text('إرسال الطلب لا يعني تأكيد الموعد؛ ينتظر موافقة الطبيب.', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
    ]),
  );
}
