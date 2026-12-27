import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/api/api_client.dart';
import 'package:sehati_app/features/patient/appointment_booking_page.dart';

class _FakeApiClient extends ApiClient {
  _FakeApiClient({
    required this.branches,
    required this.familyMembers,
  });

  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> familyMembers;
  Map<String, dynamic>? lastBookingBody;

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
  }) async {
    if (path == '/api/v1/family-members') {
      return {'items': familyMembers};
    }
    if (path.endsWith('/branches')) {
      return {'items': branches};
    }
    return {'items': <Map<String, dynamic>>[]};
  }

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool auth = true,
  }) async {
    if (path == '/api/v1/appointments') {
      lastBookingBody = body;
      return {'status': 'OK', 'number': 4, 'time': '10:30'};
    }
    return <String, dynamic>{};
  }

  @override
  void close() {}
}

Map<String, dynamic> _weeklySchedule({required bool enabled}) => {
      for (var weekday = 1; weekday <= 7; weekday++)
        '$weekday': {
          'enabled': enabled,
          'startHour': 9,
          'endHour': 17,
          'slotMinutes': 30,
          'dailyCapacity': 20,
        },
    };

Map<String, dynamic> _doctor() => {
      'uid': 'doctor-1',
      'name': 'د. سارة',
      'specialty': 'قلبية',
      'city': 'دمشق',
      'workDays': [1, 2, 3, 4, 5, 6, 7],
      'available': true,
    };

void main() {
  testWidgets('booking sends selected branch and family beneficiary to API',
      (tester) async {
    final api = _FakeApiClient(
      branches: [
        {
          'id': 'branch-1',
          'name': 'الفرع الرئيسي',
          'city': 'دمشق',
          'workingHours': _weeklySchedule(enabled: true),
        },
      ],
      familyMembers: [
        {'id': 'family-1', 'fullName': 'ليلى المريضة'},
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: AppointmentBookingPage(doctor: _doctor(), apiClient: api),
    ));
    await tester.pumpAndSettle();

    final dropdowns = find.byType(DropdownButtonFormField<String>);
    expect(dropdowns, findsNWidgets(3));
    await tester.ensureVisible(dropdowns.at(1));
    await tester.tap(dropdowns.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ليلى المريضة').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('إرسال طلب الحجز'));
    await tester.tap(find.text('إرسال طلب الحجز'));
    await tester.pumpAndSettle();

    expect(api.lastBookingBody, isNotNull);
    expect(api.lastBookingBody!['doctorId'], 'doctor-1');
    expect(api.lastBookingBody!['branchId'], 'branch-1');
    expect(api.lastBookingBody!['familyMemberId'], 'family-1');
    expect(api.lastBookingBody!['visitType'], 'CONSULTATION');
    expect(api.lastBookingBody!['date'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
  });

  testWidgets('booking is unavailable when the selected branch is closed all week',
      (tester) async {
    final api = _FakeApiClient(
      branches: [
        {
          'id': 'branch-closed',
          'name': 'فرع مغلق',
          'workingHours': _weeklySchedule(enabled: false),
        },
      ],
      familyMembers: const [],
    );

    await tester.pumpWidget(MaterialApp(
      home: AppointmentBookingPage(doctor: _doctor(), apiClient: api),
    ));
    await tester.pumpAndSettle();

    expect(find.text('لا توجد أيام استقبال متاحة لهذا الفرع حالياً.'), findsOneWidget);
    final submit = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'إرسال طلب الحجز'),
    );
    expect(submit.onPressed, isNull);
    expect(api.lastBookingBody, isNull);
  });
}
