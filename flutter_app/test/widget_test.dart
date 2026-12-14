import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/main.dart';

void main() {
  testWidgets('shows Arabic Sehati starter screen', (tester) async {
    await tester.pumpWidget(const SehatiApp());

    expect(find.text('صحتي'), findsOneWidget);
    expect(find.text('الخدمات الرئيسية'), findsOneWidget);
    expect(find.text('الأطباء والتخصصات'), findsOneWidget);
  });
}
