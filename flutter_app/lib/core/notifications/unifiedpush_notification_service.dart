import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:unifiedpush/unifiedpush.dart';

import '../api/api_client.dart';

/// Android background delivery through a user-selected UnifiedPush distributor.
class UnifiedPushNotificationService {
  UnifiedPushNotificationService._();

  static const instance = 'sehati-main';
  static final ApiClient _api = ApiClient();
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _notificationsReady = false;

  static Future<void> initialize() async {
    if (!Platform.isAndroid || _initialized) return;
    await _initializeLocalNotifications();
    await UnifiedPush.initialize(
      onNewEndpoint: _onNewEndpoint,
      onRegistrationFailed: _onRegistrationFailed,
      onUnregistered: _onUnregistered,
      onMessage: _onMessage,
    );
    _initialized = true;
  }

  static Future<void> _initializeLocalNotifications() async {
    if (_notificationsReady) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _notifications.initialize(settings);
    _notificationsReady = true;
  }

  static Future<bool> registerWithDistributor(BuildContext context) async {
    if (!Platform.isAndroid) return false;
    try {
      await initialize();
      var available = await UnifiedPush.tryUseCurrentOrDefaultDistributor();
      if (!available) {
        final distributors = await UnifiedPush.getDistributors();
        if (distributors.isEmpty) {
          if (context.mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              const SnackBar(
                content: Text('لتفعيل الإشعارات بالخلفية، ثبّت ntfy أو موزّع UnifiedPush متوافق أولاً.'),
              ),
            );
          }
          return false;
        }
        if (!context.mounted) return false;
        final selected = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('اختيار موزّع الإشعارات'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: distributors.map((distributor) => ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: Text(distributor, textDirection: TextDirection.ltr),
                onTap: () => Navigator.pop(dialogContext, distributor),
              )).toList(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('لاحقاً'),
              ),
            ],
          ),
        );
        if (selected == null) return false;
        await UnifiedPush.saveDistributor(selected);
        available = true;
      }
      if (!available) return false;

      final android = _notifications
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();

      String? vapid;
      try {
        final config = await _api.get('/api/v1/notifications/push-config');
        final value = config['vapidPublicKey']?.toString();
        if (value != null && value.isNotEmpty) vapid = value;
      } catch (_) {}

      await UnifiedPush.register(instance: instance, vapid: vapid);
      return true;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(content: Text('تعذر تفعيل الإشعارات بالخلفية حالياً. حاول مرة أخرى لاحقاً.')),
        );
      }
      return false;
    }
  }

  static Future<void> _onNewEndpoint(
    PushEndpoint endpoint,
    String receivedInstance,
  ) async {
    if (receivedInstance != instance || endpoint.pubKeySet == null) return;
    try {
      await _api.put(
        '/api/v1/notifications/push-registration',
        body: {
          'instance': instance,
          'endpoint': endpoint.url,
          'keys': {
            'p256dh': endpoint.pubKeySet!.pubKey,
            'auth': endpoint.pubKeySet!.auth,
          },
        },
      );
    } catch (_) {
      // Registration can be retried when the authenticated session starts again.
    }
  }

  static void _onRegistrationFailed(FailedReason reason, String receivedInstance) {
    if (receivedInstance == instance) {
      // The next authenticated app launch retries registration.
    }
  }

  static Future<void> _onUnregistered(String receivedInstance) async {
    if (receivedInstance != instance) return;
    try {
      await _api.delete('/api/v1/notifications/push-registration');
    } catch (_) {}
  }

  static Future<void> _onMessage(
    PushMessage message,
    String receivedInstance,
  ) async {
    if (receivedInstance != instance || !message.decrypted) return;
    try {
      final decoded = jsonDecode(utf8.decode(message.content));
      if (decoded is! Map<String, dynamic>) return;
      final notificationId = decoded['notificationId']?.toString() ?? '';
      if (notificationId.isEmpty) return;

      final response = await _api.get('/api/v1/notifications');
      final items = response['items'];
      if (items is! List) return;
      var found = false;
      for (final item in items) {
        if (item is Map && item['id']?.toString() == notificationId) {
          found = true;
          break;
        }
      }
      if (!found) return;

      await _initializeLocalNotifications();
      await _notifications.show(
        notificationId.hashCode & 0x7fffffff,
        'صحتي - إشعار جديد',
        'لديك تحديث جديد. افتح التطبيق لعرض التفاصيل.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'sehati_background_updates',
            'تحديثات صحتي',
            channelDescription: 'تنبيهات وصول تحديثات جديدة إلى حسابك',
            importance: Importance.max,
            priority: Priority.high,
            visibility: NotificationVisibility.private,
            playSound: true,
          ),
        ),
        payload: notificationId,
      );
    } catch (_) {
      // A later app launch recovers any missed notification from the API.
    }
  }

  static Future<void> unregister() async {
    if (!Platform.isAndroid) return;
    try {
      await _api.delete('/api/v1/notifications/push-registration');
    } catch (_) {}
    if (!_initialized) return;
    try {
      await UnifiedPush.unregister(instance);
    } catch (_) {}
  }
}
