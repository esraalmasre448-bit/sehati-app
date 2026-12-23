import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehati_app/main.dart';

void main() {
  testWidgets('patient shell has one drawer menu and no 360px overflow at 1.3 text scale', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: SehatiHomePage(user: const {'name': 'Test Patient'}, onLogout: () async {}),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.menu), findsOneWidget);
    expect(find.byIcon(Icons.menu_rounded), findsNothing);
    expect(find.text('التخصصات'), findsOneWidget);
    expect(find.text('التخصصات التشخيصية والمخبرية'), findsOneWidget);
    expect(find.text('الأطباء القريبين'), findsOneWidget);
    expect(find.text('مواعيدي'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
