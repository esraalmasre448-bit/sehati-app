import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/doctor/doctor_analytics_page.dart';

void main() {
  testWidgets('daily activity chart shows totals and completed counts',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DoctorAnalyticsDailyActivity(
            items: [
              {'date': '2026-12-19', 'total': 4, 'completed': 2},
              {'date': '2026-12-20', 'total': 0, 'completed': 0},
            ],
          ),
        ),
      ),
    );

    expect(find.text('2026-12-19'), findsOneWidget);
    expect(find.text('4 موعد · مكتملة 2'), findsOneWidget);
    expect(find.text('2026-12-20'), findsOneWidget);
    expect(find.text('0 موعد · مكتملة 0'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));
  });

  testWidgets('daily activity handles missing and nonnumeric values',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DoctorAnalyticsDailyActivity(
            items: [
              {'date': '2026-12-20', 'total': 'invalid'},
            ],
          ),
        ),
      ),
    );

    expect(find.text('0 موعد · مكتملة 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
