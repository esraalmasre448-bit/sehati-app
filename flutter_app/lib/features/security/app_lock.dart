import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Local-only application lock. The PIN and its derived key never leave the device.
class AppLockStore {
  AppLockStore._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static final ValueNotifier<bool> enabledNotifier = ValueNotifier<bool>(false);
  static const _enabledKey = 'app_lock_enabled_v1';
  static const _saltKey = 'app_lock_salt_v1';
  static const _hashKey = 'app_lock_hash_v1';
  static const _failsKey = 'app_lock_fails_v1';
  static const _biometricKey = 'app_lock_biometric_v1';
  static final LocalAuthentication _localAuth = LocalAuthentication();

  static Future<bool> biometricEnabled() async =>
      (await _storage.read(key: _biometricKey)) == 'true';

  static Future<bool> biometricAvailable() async {
    try {
      return await _localAuth.isDeviceSupported() &&
          await _localAuth.canCheckBiometrics &&
          (await _localAuth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) { return false; }
  }

  static Future<bool> authenticateBiometric() async {
    try {
      if (!await biometricAvailable()) return false;
      return await _localAuth.authenticate(
        localizedReason: 'تحقق من هويتك لفتح تطبيق طريق صحتي',
        options: const AuthenticationOptions(
          biometricOnly: true, stickyAuth: true, useErrorDialogs: true,
        ),
      );
    } catch (_) { return false; }
  }

  static Future<void> setBiometricEnabled(bool enabled) async {
    if (enabled && !await biometricAvailable()) {
      throw StateError('Biometric authentication is not available.');
    }
    await _storage.write(key: _biometricKey, value: enabled ? 'true' : 'false');
  }
  static const int maxAttempts = 5;
  static const int _iterations = 120000;
  static const int _keyLength = 32;

  static Future<bool> isEnabled() async =>
      (await _storage.read(key: _enabledKey)) == 'true';

  static bool validPin(String pin) => pin.length >= 4 && pin.length <= 32;

  static Future<void> enable(String pin) async {
    if (!validPin(pin)) throw ArgumentError('PIN must contain 4–32 characters.');
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final digest = _pbkdf2(utf8.encode(pin), salt, _iterations, _keyLength);
    await _storage.write(key: _saltKey, value: base64UrlEncode(salt));
    await _storage.write(key: _hashKey, value: base64UrlEncode(digest));
    await _storage.write(key: _failsKey, value: '0');
    await _storage.write(key: _enabledKey, value: 'true');
    enabledNotifier.value = true;
  }

  static Future<bool> verify(String pin) async {
    if (await failedAttempts() >= maxAttempts) return false;
    final saltText = await _storage.read(key: _saltKey);
    final hashText = await _storage.read(key: _hashKey);
    if (saltText == null || hashText == null) return false;
    final expected = base64Url.decode(hashText);
    final actual = _pbkdf2(utf8.encode(pin), base64Url.decode(saltText),
        _iterations, _keyLength);
    if (!_constantTimeEquals(actual, expected)) {
      final attempts = await failedAttempts() + 1;
      await _storage.write(key: _failsKey, value: attempts.toString());
      return false;
    }
    await resetFailedAttempts();
    return true;
  }

  static Future<int> failedAttempts() async =>
      int.tryParse(await _storage.read(key: _failsKey) ?? '0') ?? 0;

  static Future<int> remainingAttempts() async =>
      max(0, maxAttempts - await failedAttempts());

  static Future<void> resetFailedAttempts() =>
      _storage.write(key: _failsKey, value: '0');

  static Future<void> disable() async {
    await _storage.delete(key: _enabledKey);
    await _storage.delete(key: _saltKey);
    await _storage.delete(key: _hashKey);
    await _storage.delete(key: _failsKey);
    await _storage.delete(key: _biometricKey);
    enabledNotifier.value = false;
  }

  static List<int> _pbkdf2(List<int> password, List<int> salt, int rounds, int length) {
    final hmac = Hmac(sha256, password);
    final blocks = (length / 32).ceil();
    final output = <int>[];
    for (var block = 1; block <= blocks; block++) {
      final initial = <int>[...salt, (block >> 24) & 255, (block >> 16) & 255,
        (block >> 8) & 255, block & 255];
      var u = hmac.convert(initial).bytes;
      final accumulator = List<int>.from(u);
      for (var i = 1; i < rounds; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < accumulator.length; j++) {
          accumulator[j] ^= u[j];
        }
      }
      output.addAll(accumulator);
    }
    return output.take(length).toList(growable: false);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    var difference = a.length ^ b.length;
    final length = min(a.length, b.length);
    for (var i = 0; i < length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}

class AppLockGate extends StatefulWidget {
  const AppLockGate({super.key, required this.child, required this.onMaxAttempts});
  final Widget child;
  final Future<void> Function() onMaxAttempts;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  bool _ready = false;
  bool _enabled = false;
  bool _locked = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppLockStore.enabledNotifier.addListener(_onEnabledChanged);
    _load();
  }

  void _onEnabledChanged() {
    if (!mounted) return;
    setState(() {
      _enabled = AppLockStore.enabledNotifier.value;
      _locked = _enabled;
    });
  }

  Future<void> _load() async {
    try {
      final enabled = await AppLockStore.isEnabled();
      if (!mounted) return;
      AppLockStore.enabledNotifier.value = enabled;
      if (!mounted) return;
      setState(() { _enabled = enabled; _locked = enabled; _ready = true; });
    } catch (_) {
      // Fail closed: never reveal protected content when secure storage cannot
      // confirm whether a local lock is configured.
      if (mounted) setState(() { _loadFailed = true; _ready = true; });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached || state == AppLifecycleState.hidden) {
      if (_enabled && mounted) setState(() => _locked = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppLockStore.enabledNotifier.removeListener(_onEnabledChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_loadFailed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.security, size: 56, color: Colors.redAccent),
                const SizedBox(height: 16),
                const Text(
                  'تعذّر التحقق من حالة قفل التطبيق. حفاظاً على بياناتك، لن نعرض المحتوى.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async { await widget.onMaxAttempts(); },
                  child: const Text('تسجيل الخروج'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!_enabled || !_locked) return widget.child;
    return _AppLockScreen(
      onUnlocked: () => setState(() => _locked = false),
      onForgot: widget.onMaxAttempts,
    );
  }

}

class _AppLockScreen extends StatefulWidget {
  const _AppLockScreen({required this.onUnlocked, required this.onForgot});
  final VoidCallback onUnlocked;
  final Future<void> Function() onForgot;

  @override
  State<_AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<_AppLockScreen> {
  final _pin = TextEditingController();
  bool _busy = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _biometricBusy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _loadBiometrics();
  }

  Future<void> _loadBiometrics() async {
    final available = await AppLockStore.biometricAvailable();
    final enabled = available && await AppLockStore.biometricEnabled();
    if (!mounted) return;
    setState(() { _biometricAvailable = available; _biometricEnabled = enabled; });
    // Match the legacy Android flow: offer the configured biometric method
    // immediately when the lock screen appears, while keeping PIN fallback.
    if (enabled) await _unlockBiometric();
  }

  Future<void> _unlockBiometric() async {
    if (_biometricBusy || !_biometricEnabled) return;
    setState(() { _biometricBusy = true; _message = null; });
    final ok = await AppLockStore.authenticateBiometric();
    if (!mounted) return;
    if (ok) {
      await AppLockStore.resetFailedAttempts();
      widget.onUnlocked();
    } else {
      setState(() => _message = 'تعذر التحقق بالبصمة أو الوجه. استخدم رمز القفل.');
    }
    if (mounted) setState(() => _biometricBusy = false);
  }

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_busy || _pin.text.isEmpty) return;
    setState(() { _busy = true; _message = null; });
    final valid = await AppLockStore.verify(_pin.text);
    if (!mounted) return;
    if (valid) {
      widget.onUnlocked();
    } else {
      final remaining = await AppLockStore.remainingAttempts();
      _pin.clear();
      setState(() => _message = remaining == 0
          ? 'انتهت المحاولات. سيتم تسجيل الخروج.'
          : 'الرمز غير صحيح. المحاولات المتبقية: $remaining');
      if (remaining == 0) await widget.onForgot();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock_rounded, size: 72, color: Color(0xff20c9ff)),
              const SizedBox(height: 18),
              const Text('التطبيق مقفل', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('أدخل رمز القفل للمتابعة'),
              const SizedBox(height: 20),
              TextField(
                controller: _pin,
                obscureText: true,
                autofocus: true,
                textDirection: TextDirection.ltr,
                onSubmitted: (_) => _unlock(),
                decoration: const InputDecoration(labelText: 'رمز القفل', prefixIcon: Icon(Icons.password)),
              ),
              if (_message != null) ...[
                const SizedBox(height: 12),
                Text(_message!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 16),
              if (_biometricAvailable && _biometricEnabled) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: OutlinedButton.icon(
                  onPressed: _biometricBusy ? null : _unlockBiometric,
                  icon: const Icon(Icons.fingerprint),
                  label: Text(_biometricBusy ? 'جارٍ التحقق...' : 'فتح بالبصمة أو الوجه'),
                )),
              ],
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: FilledButton(
                onPressed: _busy ? null : _unlock,
                child: Text(_busy ? 'جارٍ التحقق...' : 'فتح التطبيق'),
              )),
              TextButton(
                onPressed: () async { await widget.onForgot(); },
                child: const Text('نسيت الرمز؟ سجّل خروج'),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}

class AppLockSettingsSection extends StatefulWidget {
  const AppLockSettingsSection({super.key});
  @override
  State<AppLockSettingsSection> createState() => _AppLockSettingsSectionState();
}

class _AppLockSettingsSectionState extends State<AppLockSettingsSection> {
  bool _enabled = false;
  bool _biometric = false;
  bool _biometricAvailable = false;
  bool _loading = true;
  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    final enabled = await AppLockStore.isEnabled();
    final available = await AppLockStore.biometricAvailable();
    final biometric = available && await AppLockStore.biometricEnabled();
    if (mounted) setState(() { _enabled = enabled; _biometricAvailable = available; _biometric = biometric; _loading = false; });
  }

  Future<void> _configure({required bool changing}) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final repeat = TextEditingController();
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) =>
        AlertDialog(
          title: Text(changing ? 'تغيير رمز القفل' : 'تفعيل قفل التطبيق'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            if (changing) TextField(controller: current, obscureText: true,
              decoration: const InputDecoration(labelText: 'الرمز الحالي')),
            TextField(controller: next, obscureText: true,
              decoration: const InputDecoration(labelText: 'الرمز الجديد')),
            TextField(controller: repeat, obscureText: true,
              decoration: const InputDecoration(labelText: 'تأكيد الرمز')),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
            const Text('من 4 إلى 32 خانة. يُحفظ الرمز مشفّراً على هذا الجهاز فقط.'),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () async {
              if (changing && !await AppLockStore.verify(current.text)) {
                update(() => error = 'الرمز الحالي غير صحيح'); return;
              }
              if (!AppLockStore.validPin(next.text)) {
                update(() => error = 'يجب أن يكون الرمز من 4 إلى 32 خانة'); return;
              }
              if (next.text != repeat.text) {
                update(() => error = 'الرمزان غير متطابقين'); return;
              }
              await AppLockStore.enable(next.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            }, child: const Text('حفظ')),
          ],
        )),
    );
    current.dispose(); next.dispose(); repeat.dispose();
    if (saved == true) await _refresh();
  }

  Future<void> _toggleBiometric(bool value) async {
    if (value) {
      final verified = await AppLockStore.authenticateBiometric();
      if (!verified) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لم يتم التحقق. لم يتم تفعيل فتح البصمة.')));
        return;
      }
    }
    await AppLockStore.setBiometricEnabled(value);
    if (mounted) setState(() => _biometric = value);
  }

  Future<void> _disable() async {
    final pin = TextEditingController();
    String? error;
    final disabled = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, update) =>
        AlertDialog(
          title: const Text('إيقاف قفل التطبيق'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: pin, obscureText: true,
              decoration: const InputDecoration(labelText: 'الرمز الحالي')),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.redAccent)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () async {
              if (!await AppLockStore.verify(pin.text)) {
                update(() => error = 'الرمز غير صحيح'); return;
              }
              await AppLockStore.disable();
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            }, child: const Text('إيقاف')),
          ],
        )),
    );
    pin.dispose();
    if (disabled == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const ListTile(title: Text('قفل التطبيق'), trailing: CircularProgressIndicator());
    return Column(
      children: [
        Card(child: ListTile(
          leading: Icon(_enabled ? Icons.lock : Icons.lock_open),
          title: const Text('قفل التطبيق'),
          subtitle: Text(_enabled ? 'مفعّل على هذا الجهاز' : 'حماية التطبيق برمز محلي'),
          trailing: _enabled
            ? PopupMenuButton<String>(
                onSelected: (value) => value == 'change' ? _configure(changing: true) : _disable(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'change', child: Text('تغيير الرمز')),
                  PopupMenuItem(value: 'disable', child: Text('إيقاف القفل')),
                ],
              )
            : IconButton(icon: const Icon(Icons.add_moderator), onPressed: () => _configure(changing: false)),
        )),
        if (_enabled && _biometricAvailable)
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            secondary: const Icon(Icons.fingerprint),
            title: const Text('فتح بالبصمة أو الوجه'),
            subtitle: const Text('يتطلب تحققاً حيوياً على الجهاز'),
            value: _biometric,
            onChanged: _toggleBiometric,
          ),
      ],
    );
  }
}
