import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class AccountDeletionSection extends StatefulWidget {
  const AccountDeletionSection({super.key, required this.onDeleted});
  final Future<void> Function() onDeleted;

  @override
  State<AccountDeletionSection> createState() => _AccountDeletionSectionState();
}

class _AccountDeletionSectionState extends State<AccountDeletionSection> {
  final api = ApiClient();
  bool busy = false;

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  Future<void> _confirmDeletion() async {
    final password = TextEditingController();
    String? error;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('حذف الحساب نهائياً'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'سيتم تعطيل تسجيل الدخول وحذف بيانات الحساب الخاصة والملفات والمحادثات. '
                'ستبقى سجلات المواعيد والوصفات الطبية بعد إخفاء بيانات الهوية. '
                'هذا الإجراء لا يمكن التراجع عنه.',
                style: TextStyle(height: 1.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'كلمة المرور الحالية'),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(error!, style: const TextStyle(color: Colors.red)),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () {
                if (password.text.isEmpty) {
                  update(() => error = 'أدخل كلمة المرور لتأكيد الحذف.');
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('حذف نهائي', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) {
      password.dispose();
      return;
    }
    setState(() => busy = true);
    try {
      await api.delete('/api/v1/auth/me', body: {'password': password.text});
      password.dispose();
      await widget.onDeleted();
    } on ApiException catch (e) {
      password.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      password.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حذف الحساب. لم يتم إنهاء العملية.')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.delete_forever_outlined, color: Colors.red),
      title: const Text('حذف حسابي', style: TextStyle(color: Colors.red)),
      subtitle: const Text('حذف بيانات الحساب وتعطيل تسجيل الدخول'),
      trailing: busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.chevron_left),
      enabled: !busy,
      onTap: busy ? null : _confirmDeletion,
    ),
  );
}
