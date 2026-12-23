import 'dart:io';

import 'package:flutter/material.dart';

import 'unifiedpush_notification_service.dart';

class UnifiedPushSettingsCard extends StatefulWidget {
  const UnifiedPushSettingsCard({super.key});

  @override
  State<UnifiedPushSettingsCard> createState() => _UnifiedPushSettingsCardState();
}

class _UnifiedPushSettingsCardState extends State<UnifiedPushSettingsCard> {
  bool _enabled = false;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final enabled = await UnifiedPushNotificationService.isEnabled();
    if (!mounted) return;
    setState(() {
      _enabled = enabled;
      _loading = false;
    });
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() => _busy = true);
    var succeeded = false;
    try {
      if (_enabled) {
        await UnifiedPushNotificationService.disable();
        succeeded = true;
      } else {
        succeeded = await UnifiedPushNotificationService.registerWithDistributor(context);
      }
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      if (succeeded) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(_enabled
                ? 'تم إرسال طلب تفعيل الإشعارات بالخلفية.'
                : 'تم إيقاف الإشعارات بالخلفية على هذا الجهاز.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.notifications_active_outlined),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'الإشعارات بالخلفية',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'تسمح بوصول تنبيه عام عند وصول تحديث جديد حتى لو لم تكن شاشة الإشعارات مفتوحة. لتجنب FCM ثبّت نسخة ntfy من F-Droid، واسمح لها بالعمل بالخلفية، ثم اخترها كموزّع. تحتاج إنترنت، وقد يقيّد Android الإرسال بعد الإيقاف القسري أو بسبب إدارة البطارية.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _loading || _busy ? null : _toggle,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(_enabled ? Icons.notifications_off_outlined : Icons.notifications_active_outlined),
                label: Text(
                  _loading
                      ? 'جارٍ التحقق...'
                      : _busy
                          ? 'جارٍ التنفيذ...'
                          : _enabled
                              ? 'إيقاف الإشعارات بالخلفية'
                              : 'تفعيل الإشعارات بالخلفية',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
