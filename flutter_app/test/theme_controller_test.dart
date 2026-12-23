import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sehati_app/core/theme/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final controller = AppThemeController.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('fresh install defaults to dark mode', () async {
    await controller.load();
    expect(controller.mode, ThemeMode.dark);
    expect(controller.isDark, isTrue);
  });

  test('explicit saved light preference is preserved', () async {
    await controller.setMode(ThemeMode.light);
    await controller.load();
    expect(controller.mode, ThemeMode.light);
    expect(controller.isDark, isFalse);
  });
}
