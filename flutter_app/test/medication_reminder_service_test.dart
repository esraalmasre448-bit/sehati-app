import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/notifications/medication_reminder_service.dart';

void main() {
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
}
