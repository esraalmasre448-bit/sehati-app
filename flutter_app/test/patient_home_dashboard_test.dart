import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehati_app/main.dart';

void main() {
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

    final outerScroll = find.byType(Scrollable).first;
    for (final specialty in const [
      'طب العيون', 'عظمية ومفاصل', 'قلبية', 'طب الأسنان',
      'أعصاب', 'طب الأطفال', 'نسائية وتوليد', 'جلدية',
    ]) {
      await tester.scrollUntilVisible(find.text(specialty), 220, scrollable: outerScroll);
      expect(find.text(specialty), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.text('كل التخصصات'), 220, scrollable: outerScroll);
    expect(find.text('كل التخصصات'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('أطباء وعيادات'), 220, scrollable: outerScroll);
    expect(find.text('أطباء وعيادات'), findsOneWidget);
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
