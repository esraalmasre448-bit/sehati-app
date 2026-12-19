import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/patient/privacy_page.dart';

void main() {
  testWidgets('privacy page explains data handling without claiming Firebase storage', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPage()));
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
    expect(find.text('خصوصيتك مهمة'), findsOneWidget);
    await tester.tap(find.text('مكان المعالجة والتخزين'));
    await tester.pumpAndSettle();
    expect(find.textContaining('واجهة طريق صحتي البرمجية المركزية'), findsOneWidget);
    expect(find.textContaining('Firebase'), findsNothing);
  });
}
