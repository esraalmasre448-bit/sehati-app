import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/main.dart';

void main() {
 testWidgets('shows clear Firebase setup guidance when platform config is absent', (tester) async {
  await tester.pumpWidget(const SehatiApp(firebaseReady:false,firebaseError:'missing platform config'));
  expect(find.text('إعداد Firebase غير مكتمل'), findsOneWidget);
  expect(find.textContaining('sehati-92e5e'), findsOneWidget);
 });
}
