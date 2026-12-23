/// Kotlin-compatible weekday semantics for doctor profiles and patient booking.
///
/// Values match java.util.Calendar: Sunday=1 through Saturday=7.
const List<int> doctorWorkDayOrder = [7, 1, 2, 3, 4, 5, 6];

const Map<int, String> doctorWorkDayNames = {
  1: 'الأحد',
  2: 'الاثنين',
  3: 'الثلاثاء',
  4: 'الأربعاء',
  5: 'الخميس',
  6: 'الجمعة',
  7: 'السبت',
};

Set<int> normalizeDoctorWorkDays(Object? raw) {
  if (raw is! List) return {1, 2, 3, 4, 5, 6, 7};
  final days = raw
      .whereType<num>()
      .map((value) => value.toInt())
      .where((day) => day >= 1 && day <= 7)
      .toSet();
  return days.isEmpty ? {1, 2, 3, 4, 5, 6, 7} : days;
}

/// Converts Dart DateTime.weekday (Monday=1, Sunday=7) to Calendar's 1..7.
int calendarWeekDay(DateTime date) => date.weekday % 7 + 1;

bool hasRestrictedDoctorWorkDays(Object? raw) =>
    normalizeDoctorWorkDays(raw).length < 7;

String doctorWorkDaysLabel(Iterable<int> days) => doctorWorkDayOrder
    .where(days.toSet().contains)
    .map((day) => doctorWorkDayNames[day]!)
    .join('، ');

/// Mirrors Kotlin workDayCalendars: scan today through the next 30 days,
/// returning up to seven dates that match the doctor's configured weekdays.
List<DateTime> nextDoctorWorkDays(
  Object? raw, {
  DateTime? from,
  int count = 7,
}) {
  if (count <= 0) return const [];
  final days = normalizeDoctorWorkDays(raw);
  final today = from ?? DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  final result = <DateTime>[];
  for (var offset = 0; offset <= 30 && result.length < count; offset++) {
    final candidate = start.add(Duration(days: offset));
    if (days.contains(calendarWeekDay(candidate))) result.add(candidate);
  }
  if (result.isEmpty) result.add(start);
  return result;
}
