import 'dart:collection';
import 'dart:async';
import 'package:flutter/material.dart';
import '../audio/booking_sound_cues.dart';
import 'notification_event_hub.dart';
import 'unifiedpush_notification_service.dart';

/// Owns the live notification stream for the whole authenticated app session.
class NotificationSessionHost extends StatefulWidget {
  const NotificationSessionHost({
    super.key,
    required this.userId,
    required this.child,
  });

  final String userId;
  final Widget child;

  @override
  State<NotificationSessionHost> createState() =>
      _NotificationSessionHostState();
}

class _NotificationSessionHostState extends State<NotificationSessionHost>
    with WidgetsBindingObserver {
  bool _foreground = true;
  StreamSubscription<Map<String, dynamic>>? _events;
  final LinkedHashSet<String> _seenIds = LinkedHashSet<String>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    notificationEventHub.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(UnifiedPushNotificationService.registerWithDistributor(context));
      }
    });
    _events = notificationEventHub.events.listen(_showNotification);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
  }

  void _showNotification(Map<String, dynamic> event) {
    if (!mounted || !_foreground || event['_event'] == 'ready') return;
    final id = (event['id'] ?? '').toString();
    if (id.isEmpty || !_seenIds.add(id)) return;
    if (_seenIds.length > 300) _seenIds.remove(_seenIds.first);

    final title = (event['title'] ?? 'إشعار جديد').toString().trim();
    final body = (event['body'] ?? '').toString().trim();
    final data = event['data'];
    if (data is Map && data['soundKey'] == 'booking_accepted') {
      BookingSoundCues.playNotificationOnce(id, 'booking_accepted');
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (body.isNotEmpty) Text(body),
            ],
          ),
        ),
      );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events?.cancel();
    unawaited(notificationEventHub.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
