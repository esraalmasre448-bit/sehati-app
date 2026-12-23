import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/api/api_config.dart';

void main() {
  test('missing API base URL is rejected before any request is sent', () {
    expect(ApiConfig.isConfigured, isFalse);
    expect(
      () => ApiConfig.endpoint('/healthz'),
      throwsA(isA<ApiConfigurationException>()),
    );
  });
}
