import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native Android medication alarms are one-shot, offline and expiry bounded', () {
    final source = File('tool/android_native/MedicationAlarmScheduler.kt').readAsStringSync();
    expect(source, contains('setExactAndAllowWhileIdle'));
    expect(source, contains('scheduledDate.isAfter(LocalDate.parse(endDate))'));
    expect(source, contains('add(Calendar.DAY_OF_YEAR, 1)'));
    expect(source, contains('ACTION_BOOT_COMPLETED'));
    expect(source, contains('ACTION_TIMEZONE_CHANGED'));
    expect(source, contains('TIMEZONE_OFFSET_CHANGED'));
    expect(source, contains('ACTION_DATE_CHANGED'));
    expect(source, contains('ACTION_TAKEN'));
    expect(source, contains('ACTION_SNOOZE'));
    expect(source, contains('isLooping = true'));
    expect(source, contains('startForeground'));
    expect(source, contains('FOREGROUND_SERVICE_TYPE_SYSTEM_EXEMPTED'));
    expect(source, contains('setFullScreenIntent'));
    expect(source, contains('POST_NOTIFICATIONS'));
    expect(source, contains('ACTION_DISMISS_RINGING'));
    expect(source, contains('medication_local_reminders'));
    expect(source, contains('medication_dose_log'));
    expect(source, contains('legacyThreeFieldPlan'));
    expect(source, contains('migrateLegacyDoseLog'));
    expect(source, contains('put("ownerUserId", ownerUserId)'));
    expect(source, contains('fun doseLog(context: Context, ownerUserId: String)'));
    expect(source, contains('it["ownerUserId"] == ownerUserId'));
    expect(source, contains('val actionKey = if (action == ACTION_TAKEN) "taken" else "snooze"'));
    expect(source, isNot(contains('zonedSchedule')));
    expect(source, isNot(contains('FirebaseFirestore')));
    expect(source, isNot(contains('http.get')));
  });
}
