import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/api/api_diagnostics_page.dart';

void main() {
  testWidgets('diagnostics screen explains an unconfigured API', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ApiDiagnosticsPage()));
    expect(find.text('غير مضبوط'), findsOneWidget);
    await tester.tap(find.text('فحص الاتصال'));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.textContaining('عنوان خادم طريق صحتي غير مضبوط'), findsOneWidget);
  });
}
