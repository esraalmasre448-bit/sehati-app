import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/auth/auth_page.dart' show AuthPage;

void main() {
  Future<void> openPatientRegistration(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: AuthPage(onAuthenticated: () {})));
    await tester.pump();
    await tester.tap(find.text('إنشاء حساب جديد'));
    await tester.pump();
  }

  testWidgets('patient registration requires matching password confirmation', (tester) async {
    await openPatientRegistration(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'مريض تجريبي');
    await tester.enterText(fields.at(1), '+963912345678');
    await tester.enterText(fields.at(2), 'patient@example.test');
    await tester.enterText(fields.at(3), 'PatientPassword123');
    await tester.enterText(fields.at(4), 'DifferentPassword123');
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pump();
    expect(find.text('كلمتا السر غير متطابقتين.'), findsOneWidget);
  });

  testWidgets('patient registration rejects a non-international optional phone', (tester) async {
    await openPatientRegistration(tester);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'مريض تجريبي');
    await tester.enterText(fields.at(1), '0912345678');
    await tester.enterText(fields.at(2), 'patient@example.test');
    await tester.enterText(fields.at(3), 'PatientPassword123');
    await tester.enterText(fields.at(4), 'PatientPassword123');
    await tester.tap(find.text('إنشاء الحساب'));
    await tester.pump();
    expect(find.text('اكتب رقم الهاتف بالصيغة الدولية أو اتركه فارغاً'), findsOneWidget);
  });

  testWidgets('senior accessibility mode increases text scale', (tester) async {
    await openPatientRegistration(tester);
    final text = find.text('وضع كبار السن');
    final before = MediaQuery.textScalerOf(tester.element(text)).scale(1);
    await tester.tap(text);
    await tester.pump();
    final after = MediaQuery.textScalerOf(tester.element(text)).scale(1);
    expect(after, greaterThan(before));
  });
}
