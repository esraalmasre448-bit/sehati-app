import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/security/app_lock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final values = <String, String>{};
  var failReads = false;

  setUp(() {
    values.clear();
    failReads = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map? ?? {});
      switch (call.method) {
        case 'write':
          values[args['key'] as String] = args['value'] as String;
          return null;
        case 'read':
          if (failReads) throw PlatformException(code: 'storage_unavailable');
          return values[args['key'] as String];
        case 'delete':
          values.remove(args['key']);
          return null;
        default:
          return null;
      }
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, null);
  });

  test('PIN length validation matches legacy range', () {
    expect(AppLockStore.validPin('123'), isFalse);
    expect(AppLockStore.validPin('1234'), isTrue);
    expect(AppLockStore.validPin(List.filled(32, 'a').join()), isTrue);
    expect(AppLockStore.validPin(List.filled(33, 'a').join()), isFalse);
  });

  test('stores only salted hash and resets failed attempts after correct PIN', () async {
    await AppLockStore.enable('1234');
    expect(await AppLockStore.isEnabled(), isTrue);
    expect(values.containsValue('1234'), isFalse);
    expect(await AppLockStore.verify('9999'), isFalse);
    expect(await AppLockStore.failedAttempts(), 1);
    expect(await AppLockStore.verify('1234'), isTrue);
    expect(await AppLockStore.failedAttempts(), 0);
    await AppLockStore.disable();
    expect(await AppLockStore.isEnabled(), isFalse);
  });
  test('locks after five failed attempts and does not accept a correct PIN until reset', () async {
    await AppLockStore.enable('secure123');
    for (var i = 0; i < AppLockStore.maxAttempts; i++) {
      expect(await AppLockStore.verify('wrong-pin'), isFalse);
    }
    expect(await AppLockStore.failedAttempts(), AppLockStore.maxAttempts);
    expect(await AppLockStore.remainingAttempts(), 0);
    expect(await AppLockStore.verify('secure123'), isFalse);
    await AppLockStore.resetFailedAttempts();
    expect(await AppLockStore.verify('secure123'), isTrue);
  });

  test('biometric preference is local and is removed when app lock is disabled', () async {
    await AppLockStore.enable('secure123');
    await AppLockStore.setBiometricEnabled(false);
    expect(await AppLockStore.biometricEnabled(), isFalse);
    await AppLockStore.disable();
    expect(values.containsKey('app_lock_biometric_v1'), isFalse);
  });


  testWidgets('secure storage read failure keeps content hidden and offers logout',
      (tester) async {
    failReads = true;
    var loggedOut = false;
    await tester.pumpWidget(MaterialApp(
      home: AppLockGate(
        onMaxAttempts: () async { loggedOut = true; },
        child: const Scaffold(body: Text('protected content')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('protected content'), findsNothing);
    expect(find.textContaining('تعذّر التحقق من حالة قفل التطبيق'), findsOneWidget);
    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pump();
    expect(loggedOut, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('forgot PIN action invokes the logout callback', (tester) async {
    await AppLockStore.enable('1234');
    var loggedOut = false;
    await tester.pumpWidget(MaterialApp(
      home: AppLockGate(
        onMaxAttempts: () async { loggedOut = true; },
        child: const Scaffold(body: Text('protected content')),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('نسيت الرمز؟ سجّل خروج'));
    await tester.pump();
    expect(loggedOut, isTrue);
    await AppLockStore.disable();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('lock gate hides protected content and relocks after backgrounding',
      (tester) async {
    await AppLockStore.enable('1234');
    await tester.pumpWidget(MaterialApp(
      home: AppLockGate(
        onMaxAttempts: () async {},
        child: const Scaffold(body: Text('protected content')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('التطبيق مقفل'), findsOneWidget);
    expect(find.text('protected content'), findsNothing);

    // The test binding starts detached. Enter resumed before following the
    // platform's valid foreground -> background lifecycle sequence.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final gateState = tester.state(find.byType(AppLockGate));
    (gateState as dynamic).didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('فتح التطبيق'));
    await tester.pumpAndSettle();
    expect(find.text('protected content'), findsOneWidget);

    (gateState as dynamic).didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pumpAndSettle();
    expect(find.text('التطبيق مقفل'), findsOneWidget);

    await AppLockStore.disable();
    await tester.pumpAndSettle();
    expect(find.text('protected content'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
