import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/features/security/app_lock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PIN length validation matches legacy range', () {
    expect(AppLockStore.validPin('123'), isFalse);
    expect(AppLockStore.validPin('1234'), isTrue);
    expect(AppLockStore.validPin('a' * 32), isTrue);
    expect(AppLockStore.validPin('a' * 33), isFalse);
  });
}
