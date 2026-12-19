import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/security/app_lock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const storage = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final values = <String, String>{};

  setUp(() {
    values.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(storage, (call) async {
      final args = Map<String, dynamic>.from(call.arguments as Map? ?? {});
      switch (call.method) {
        case 'write':
          values[args['key'] as String] = args['value'] as String;
          return null;
        case 'read':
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
}
