import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:sehati_app/core/notifications/medication_reminder_service.dart';

void main() {
  test('keeps offline medication plans and dose logs isolated per patient account', () {
    expect(
      MedicationReminderService.plansStorageKeyForUser('patient-a'),
      isNot(MedicationReminderService.plansStorageKeyForUser('patient-b')),
    );
    expect(
      MedicationReminderService.doseLogStorageKeyForUser('patient-a'),
      isNot(MedicationReminderService.doseLogStorageKeyForUser('patient-b')),
    );
  });

  test('Android medication reminders use alarm-grade full-screen notification settings', () {
    final android = MedicationReminderService.alarmNotificationDetails.android!;
    expect(MedicationReminderService.alarmScheduleMode, AndroidScheduleMode.exactAllowWhileIdle);
    expect(android.channelId, 'sehati_medication_alarm_v2');
    expect(android.importance, Importance.max);
    expect(android.priority, Priority.max);
    expect(android.category, AndroidNotificationCategory.alarm);
    expect(android.audioAttributesUsage, AudioAttributesUsage.alarm);
    expect(android.fullScreenIntent, isTrue);
    expect(android.ongoing, isTrue);
    expect(android.autoCancel, isFalse);
    expect(android.visibility, NotificationVisibility.private);
    expect(android.sound, isA<UriAndroidNotificationSound>());
  });

  test('refreshes the active timezone used for local medication alarms', () {
    tzdata.initializeTimeZones();
    final original = tz.local.name;
    MedicationReminderService.applyLocalTimezone('Europe/London');
    expect(MedicationReminderService.localTimezoneName, 'Europe/London');
    MedicationReminderService.applyLocalTimezone(original);
    expect(MedicationReminderService.localTimezoneName, original);
  });

  test('parses multiple unique 24-hour medication times', () {
    expect(
      MedicationReminderService.parseTimes('08:00, 14:30, 20:45'),
      ['08:00', '14:30', '20:45'],
    );
    expect(
      MedicationReminderService.parseTimes(['08:00', '08:00', '23:59']),
      ['08:00', '23:59'],
    );
  });

  test('rejects invalid time entries rather than silently accepting them', () {
    expect(MedicationReminderService.parseTimes('08:00, 25:00'), ['08:00']);
    expect(MedicationReminderService.parseTimes('08:00am'), isEmpty);
    expect(MedicationReminderService.parseTimes(''), isEmpty);
  });

  test('recognizes a past plan end date', () {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final value = '${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
    expect(MedicationReminderService.isExpired(value), isTrue);
    expect(MedicationReminderService.isExpired(null), isFalse);
  });
  test('keeps a plan active through its end date and expires it the following day', () {
    final end = DateTime.utc(2026, 12, 20);
    expect(MedicationReminderService.isExpiredAt('2026-12-20', end), isFalse);
    expect(MedicationReminderService.isExpiredAt('2026-12-20', end.add(const Duration(days: 1))), isTrue);
    expect(MedicationReminderService.isExpiredAt('2026-12-21', end), isFalse);
  });

  test('fails closed for malformed non-empty end dates', () {
    final now = DateTime.utc(2026, 12, 20);
    expect(MedicationReminderService.isExpiredAt('2026-02-30', now), isTrue);
    expect(MedicationReminderService.isExpiredAt('20-12-2026', now), isTrue);
    expect(MedicationReminderService.isExpiredAt('', now), isFalse);
  });

}
