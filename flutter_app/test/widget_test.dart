import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, null);
  });


  testWidgets('patient home keeps 1.3 system text scale and fits 360px navigation', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(1.3),
          ),
          child: SehatiHomePage(
            user: const {'name': 'اختبار'},
            onLogout: () async {},
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip('الرئيسية'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final greeting = find.text('أهلاً اختبار');
    expect(greeting, findsOneWidget);
    final scale = MediaQuery.textScalerOf(tester.element(greeting)).scale(10);
    expect(scale, closeTo(13, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows Arabic API login screen when no session exists', (tester) async {
    await tester.pumpWidget(const SehatiApp());
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pumpAndSettle();
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(find.text('نسيت كلمة السر؟'), findsOneWidget);
    expect(find.text('حساب طريق صحتي'), findsOneWidget);
  });
}
