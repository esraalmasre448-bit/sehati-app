import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehati_app/features/onboarding/first_run_guide.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildGuide({required String userId, required String accountType}) {
    return MaterialApp(
      key: ValueKey('onboarding-test-app-$userId'),
      home: FirstRunGuideGate(
        key: ValueKey('first-run-guide-$userId'),
        userId: userId,
        accountType: accountType,
        child: const Scaffold(body: Text('الرئيسية')),
      ),
    );
  }

  testWidgets('patient guide advances, can be skipped, and persists per account',
      (tester) async {
    await tester.pumpWidget(buildGuide(userId: 'patient-1', accountType: 'patient'));
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بك في الطريق الصحي'), findsOneWidget);
    expect(find.text('ابحث عن الطبيب حسب الاختصاص والمدينة.'), findsOneWidget);

    await tester.tap(find.text('التالي'));
    await tester.pumpAndSettle();
    expect(find.text('دليل الاستخدام'), findsOneWidget);
    expect(find.text('افتح ملف الطبيب وراجع العنوان وأوقات الاستقبال.'), findsOneWidget);

    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool('sehati_first_run_guide_seen_patient-1'), isTrue);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('خارج الصفحة'))));
    await tester.pumpWidget(buildGuide(userId: 'patient-1', accountType: 'patient'));
    await tester.pumpAndSettle();
    expect(find.text('أهلاً بك في الطريق الصحي'), findsNothing);
  });

  testWidgets('doctor and clinic accounts receive their professional guide',
      (tester) async {
    await tester.pumpWidget(buildGuide(userId: 'doctor-1', accountType: 'doctor'));
    await tester.pumpAndSettle();

    expect(
      find.text('أكمل ملفك المهني وصورة الحساب والاختصاص والمدينة.'),
      findsOneWidget,
    );
    await tester.tap(find.text('تخطي'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Text('خارج الصفحة'))));
    await tester.pumpWidget(buildGuide(userId: 'clinic-1', accountType: 'clinic'));
    await tester.pumpAndSettle();
    expect(
      find.text('أكمل ملفك المهني وصورة الحساب والاختصاص والمدينة.'),
      findsOneWidget,
    );
  });
}
