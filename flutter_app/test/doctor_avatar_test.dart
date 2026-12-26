import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/features/patient/doctor_avatar.dart';

void main() {
  testWidgets('renders bounded base64 doctor photo', (tester) async {
    const photo =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l3sAAAAASUVORK5CYII=';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DoctorAvatar(photo: photo, name: 'طبيب', radius: 28),
        ),
      ),
    );

    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircleAvatar), findsOneWidget);
  });

  testWidgets('falls back safely for malformed photo data', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DoctorAvatar(photo: 'not-base64', name: 'طبيب', radius: 28),
        ),
      ),
    );

    expect(find.byIcon(Icons.medical_services_outlined), findsOneWidget);
  });

  testWidgets('uses a placeholder when no photo exists', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DoctorAvatar(photo: null, name: 'طبيب', radius: 28),
        ),
      ),
    );

    expect(find.byIcon(Icons.medical_services_outlined), findsOneWidget);
  });
}
