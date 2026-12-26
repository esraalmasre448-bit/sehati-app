import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sehati_app/features/patient/patient_home_doctors.dart';
import 'package:sehati_app/features/patient/patient_pages.dart';
import 'package:sehati_app/features/patient/patient_services_page.dart';

Position position(double latitude, double longitude) => Position(
  latitude: latitude,
  longitude: longitude,
  timestamp: DateTime.utc(2026, 12, 26),
  accuracy: 5,
  altitude: 0,
  altitudeAccuracy: 1,
  heading: 0,
  headingAccuracy: 1,
  speed: 0,
  speedAccuracy: 1,
  isMocked: true,
);

void main() {
  test('nearby sorting orders by distance and keeps unlocated doctors last', () {
    final doctors = <Map<String, dynamic>>[
      {'name': 'بدون إحداثيات'},
      {'name': 'الأبعد', 'latitude': 35.0, 'longitude': 36.0},
      {'name': 'الأقرب', 'latitude': 33.5, 'longitude': 36.3},
    ];

    final sorted = sortPatientHomeDoctorsByDistance(
      doctors,
      position(33.51, 36.30),
    );

    expect(sorted.map((doctor) => doctor['name']).toList(),
        ['الأقرب', 'الأبعد', 'بدون إحداثيات']);
  });

  testWidgets('services hub opens the clinic directions flow', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: PatientServicesPage(userId: 'patient-1'),
    ));

    await tester.tap(find.text('الوصول إلى العيادة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('اتجاهات العيادة'), findsOneWidget);
  });

  testWidgets('clinic directions chooser lists API-provided doctors', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: PatientClinicDirectionsPage(
        loadDoctors: () async => [
          {'uid': 'doctor-1', 'name': 'طبيب تجريبي', 'clinicName': 'عيادة النور', 'city': 'درعا'},
        ],
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('اتجاهات العيادة'), findsOneWidget);
    expect(find.text('طبيب تجريبي'), findsOneWidget);
    expect(find.textContaining('عيادة النور'), findsOneWidget);
  });

  testWidgets('home does not request location until nearby button is tapped',
      (tester) async {
    var locationRequests = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PatientHomeDoctorsSection(
          onViewAll: () {},
          loadDoctors: () async => [
            {'name': 'طبيب تجريبي', 'specialty': 'قلبية', 'city': 'درعا'},
          ],
          locatePosition: () async {
            locationRequests++;
            return position(32.6, 36.1);
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(locationRequests, 0);
    expect(find.text('طبيب تجريبي'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('patient-home-nearby-button')));
    await tester.pumpAndSettle();

    expect(locationRequests, 1);
    expect(find.text('تم ترتيب الأطباء حسب الأقرب إليك.'), findsOneWidget);
    expect(find.text('إلغاء ترتيب القرب'), findsOneWidget);
  });
}
