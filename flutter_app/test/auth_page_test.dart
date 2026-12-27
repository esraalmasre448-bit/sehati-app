import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/auth/auth_page.dart' as auth;

void main() {
  Future<void> openPatientRegistration(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: auth.AuthPage(onAuthenticated: () {}),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إنشاء حساب جديد'));
    await tester.pumpAndSettle();
  }

  testWidgets('patient registration requires matching password confirmation',
      (tester) async {
    await openPatientRegistration(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'مريض تجريبي');
    await tester.enterText(fields.at(1), '+963912345678');
    await tester.enterText(fields.at(2), 'patient@example.test');
    await tester.enterText(fields.at(3), 'PatientPassword123');
    await tester.enterText(fields.at(4), 'DifferentPassword123');

    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();

    expect(find.text('كلمتا السر غير متطابقتين.'), findsOneWidget);
  });

  testWidgets('patient registration accepts only optional E.164 phone numbers',
      (tester) async {
    await openPatientRegistration(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'مريض تجريبي');
    await tester.enterText(fields.at(1), '0912345678');
    await tester.enterText(fields.at(2), 'patient@example.test');
    await tester.enterText(fields.at(3), 'PatientPassword123');
    await tester.enterText(fields.at(4), 'PatientPassword123');

    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pumpAndSettle();

    expect(
      find.text('اكتب رقم الهاتف بالصيغة الدولية أو اتركه فارغاً'),
      findsOneWidget,
    );
  });

  testWidgets('senior accessibility mode can be enabled', (tester) async {
    await openPatientRegistration(tester);
    final toggle = find.byType(SwitchListTile);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);

    await tester.tap(find.text('وضع كبار السن'));
    await tester.pumpAndSettle();

    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
  });
}
