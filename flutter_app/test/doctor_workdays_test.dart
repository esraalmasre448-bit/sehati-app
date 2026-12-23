import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/doctor/doctor_workdays.dart';

void main() {
  test('missing, empty and invalid schedules preserve the legacy all-week default', () {
    expect(normalizeDoctorWorkDays(null), {1, 2, 3, 4, 5, 6, 7});
    expect(normalizeDoctorWorkDays([]), {1, 2, 3, 4, 5, 6, 7});
    expect(normalizeDoctorWorkDays([0, 8, 'Monday']), {1, 2, 3, 4, 5, 6, 7});
    expect(hasRestrictedDoctorWorkDays(null), isFalse);
  });

  test('Calendar weekday numbers map correctly to Dart local weekdays', () {
    expect(calendarWeekDay(DateTime(2026, 12, 20)), 1); // Sunday
    expect(calendarWeekDay(DateTime(2026, 12, 21)), 2); // Monday
    expect(calendarWeekDay(DateTime(2026, 12, 26)), 7); // Saturday
  });

  test('booking dates contain only the next configured workdays', () {
    final dates = nextDoctorWorkDays(
      [7, 2],
      from: DateTime(2026, 12, 23, 16, 45),
    );

    expect(dates, [
      DateTime(2026, 12, 26),
      DateTime(2026, 12, 28),
      DateTime(2027, 1, 2),
      DateTime(2027, 1, 4),
      DateTime(2027, 1, 9),
      DateTime(2027, 1, 11),
      DateTime(2027, 1, 16),
    ]);
    expect(dates.every((day) => [7, 2].contains(calendarWeekDay(day))), isTrue);
  });

  test('weekday labels follow the Kotlin Saturday-first display order', () {
    expect(doctorWorkDaysLabel({1, 2, 7}), 'السبت، الأحد، الاثنين');
    expect(hasRestrictedDoctorWorkDays([1, 2, 3, 4, 5, 6]), isTrue);
  });
}
