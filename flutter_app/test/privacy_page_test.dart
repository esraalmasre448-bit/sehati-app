import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/patient/privacy_page.dart';

void main() {
  testWidgets('privacy page renders the policy and contains no Firebase storage claim', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPage(userId: 'test-patient')));
    expect(find.byType(PrivacyPage), findsOneWidget);
    expect(find.text('سياسة الخصوصية'), findsOneWidget);
    expect(find.text('خصوصيتك مهمة'), findsOneWidget);
    expect(find.textContaining('Firebase'), findsNothing);
    expect(find.text('نسخة من بياناتك'), findsOneWidget);
    expect(find.text('تصدير بياناتي وحفظ ملف JSON'), findsOneWidget);
  });
}
