import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/patient/patient_pages.dart';

void main() {
  testWidgets('patient specialty home has one drawer menu and fits 360px at 1.3 text scale', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: const DoctorsPage(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.menu), findsOneWidget);
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
