import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehati_app/main.dart';

void main() {
  void expectNoLayoutError(WidgetTester tester, String stage) {
    final error = tester.takeException();
    if (error != null) debugPrint('PATIENT_HOME_LAYOUT[$stage]: $error');
    expect(error, isNull, reason: 'Dashboard layout failed at $stage: $error');
  }

  testWidgets('patient dashboard restores featured specialties and doctor section', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: SehatiHomePage(user: const {'id': 'patient-1', 'name': 'مريض تجريبي'}, onLogout: () async {}),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.3)),
        child: child!,
      ),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expectNoLayoutError(tester, 'dashboard first frame');

    final outerScroll = find.byType(Scrollable).first;
    for (final specialty in const [
      'طب العيون', 'عظمية ومفاصل', 'قلبية', 'طب الأسنان',
      'أعصاب', 'طب الأطفال', 'نسائية وتوليد', 'جلدية',
    ]) {
      await tester.scrollUntilVisible(find.text(specialty), 220, scrollable: outerScroll);
      expectNoLayoutError(tester, specialty);
      expect(find.text(specialty), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.text('كل التخصصات'), 220, scrollable: outerScroll);
    expectNoLayoutError(tester, 'all specialties');
    expect(find.text('كل التخصصات'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('أطباء وعيادات'), 220, scrollable: outerScroll);
    expectNoLayoutError(tester, 'featured doctors');
    expect(find.text('أطباء وعيادات'), findsOneWidget);
    expectNoLayoutError(tester, 'dashboard complete');
  });

  testWidgets('home search opens the doctor directory with the entered query', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: SehatiHomePage(user: const {'id': 'patient-1', 'name': 'مريض تجريبي'}, onLogout: () async {}),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final homeSearch = find.byKey(const ValueKey('patient-home-search'));
    expect(homeSearch, findsOneWidget);
    await tester.enterText(homeSearch, 'طبيب قلب');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    final directorySearch = tester.widget<TextField>(
      find.byKey(const ValueKey('doctor-directory-search')),
    );
    expect(directorySearch.controller!.text, 'طبيب قلب');
    expect(tester.takeException(), isNull);
  });

  testWidgets('home queue shortcut opens appointments', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: SehatiHomePage(user: const {'id': 'patient-1', 'name': 'مريض تجريبي'}, onLogout: () async {}),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    final queueTile = find.widgetWithText(ListTile, 'الدور والانتظار');
    await tester.scrollUntilVisible(
      queueTile, 220, scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(queueTile);
    await tester.pump();
    await tester.tap(queueTile);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.widgetWithText(AppBar, 'مواعيدي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home clinic directions shortcut opens the doctor and branch chooser', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: SehatiHomePage(user: const {'id': 'patient-1', 'name': 'مريض تجريبي'}, onLogout: () async {}),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    final directionsTile = find.widgetWithText(ListTile, 'اتجاهات العيادة');
    await tester.scrollUntilVisible(
      directionsTile, 220, scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(directionsTile);
    await tester.pump();
    await tester.tap(find.text('اتجاهات العيادة').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(
      find.widgetWithText(AppBar, 'اتجاهات العيادة'),
      findsOneWidget,
      reason: 'The shortcut must open the clinic directions chooser.',
    );
    // Doctor records are API-backed; an empty or loading response must not
    // make this navigation test depend on live backend data.
    expect(tester.takeException(), isNull);
  });

  testWidgets('featured specialty opens the existing specialty directory', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      home: SehatiHomePage(user: const {'id': 'patient-1', 'name': 'مريض تجريبي'}, onLogout: () async {}),
    ));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.home_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.scrollUntilVisible(
      find.text('طب العيون'), 220, scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('طب العيون'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('التخصصات الطبية'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
