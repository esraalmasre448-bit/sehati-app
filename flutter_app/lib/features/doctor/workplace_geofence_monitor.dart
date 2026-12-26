import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_config.dart';

/// Foreground-only geofence monitoring. Raw coordinates and route history are never uploaded.
/// Presence is explicitly reset when foreground monitoring stops so an old AT_WORK state
/// is not left behind while the app cannot observe location changes.
class WorkplaceGeofenceMonitor with WidgetsBindingObserver {
  WorkplaceGeofenceMonitor(this.api);

  final ApiClient api;
  bool get hasForegroundConsent => _consented;
  bool get hasBackgroundConsent => _backgroundConsentGranted;
  static const MethodChannel _nativeChannel = MethodChannel('com.sehati.app/workplace_geofences');
  static bool _backgroundConsentGranted = false;
  static bool _nativeBackgroundRegistered = false;
  StreamSubscription<Position>? _subscription;
  List<Map<String, dynamic>> _workplaces = [];
  String? _lastPresence;
  bool _starting = false;
  bool _consented = false;
  bool _observingLifecycle = false;

  Future<bool> hasConfiguredWorkplaces() async {
    final result = await api.get('/api/v1/doctor/workplaces');
    final rows = result['items'];
    _workplaces = rows is List
        ? rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .where((e) => e['isEnabled'] != false)
            .toList()
        : [];
    return _workplaces.isNotEmpty;
  }

  /// Called only after the doctor accepts the foreground location explanation.
  Future<void> start() async {
    if (_starting || _consented) return;
    _starting = true;
    _consented = true;
    try {
      if (!_observingLifecycle) {
        WidgetsBinding.instance.addObserver(this);
        _observingLifecycle = true;
      }
      if (!await hasConfiguredWorkplaces()) {
        await _sendOffsite();
        return;
      }
      await _startStream(requestPermission: true);
    } finally {
      _starting = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_consented) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_pauseMonitoring());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_resumeMonitoring());
    }
  }

  Future<void> _pauseMonitoring() async {
    await _subscription?.cancel();
    _subscription = null;
    if (!_nativeBackgroundRegistered) await _sendOffsite();
  }

  Future<void> _resumeMonitoring() async {
    if (!_consented || _starting || _subscription != null) return;
    _starting = true;
    try {
      if (!await hasConfiguredWorkplaces()) {
        await _sendOffsite();
        return;
      }
      // Do not repeatedly prompt after the user has made a permission choice.
      await _startStream(requestPermission: false);
      await syncNativeBackground();
    } catch (_) {
      await _sendOffsite();
    } finally {
      _starting = false;
    }
  }

  Future<void> _startStream({required bool requestPermission}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await _sendOffsite();
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestPermission) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever ||
        permission == LocationPermission.unableToDetermine) {
      await _sendOffsite();
      return;
    }

    _subscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 25,
      ),
    ).listen(
      _onPosition,
      onError: (_) {
        unawaited(_pauseMonitoring());
      },
      cancelOnError: true,
    );
  }


  /// Registers Android Play Services geofences only after Android reports
  /// the explicit "Allow all the time" location permission.
  void allowBackgroundGeofencing() {
    _backgroundConsentGranted = true;
  }

  Future<bool> syncNativeBackground() async {
    if (defaultTargetPlatform != TargetPlatform.android || !_backgroundConsentGranted) return false;
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always) {
        try {
          await _nativeChannel.invokeMethod<void>('clear');
          _nativeBackgroundRegistered = false;
        } catch (_) {}
        return false;
      }
      if (!ApiConfig.isConfigured) return false;
      if (_workplaces.isEmpty) await hasConfiguredWorkplaces();
      final access = await api.readAccessToken();
      final refresh = await api.readRefreshToken();
      if (access == null || access.isEmpty || refresh == null || refresh.isEmpty) {
        return false;
      }
      final registered = await _nativeChannel.invokeMethod<bool>('sync', {
        'accessToken': access,
        'refreshToken': refresh,
        'baseUrl': ApiConfig.baseUrl,
        'workplaces': _workplaces,
      });
      _nativeBackgroundRegistered = registered == true;
      return _nativeBackgroundRegistered;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearNativeBackground() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _nativeChannel.invokeMethod<void>('clear');
      _nativeBackgroundRegistered = false;
      _backgroundConsentGranted = false;
    } catch (_) {}
  }

  Future<void> _onPosition(Position position) async {
    Map<String, dynamic>? entered;
    var nearest = double.infinity;
    for (final workplace in _workplaces) {
      final lat = double.tryParse(workplace['latitude'].toString());
      final lng = double.tryParse(workplace['longitude'].toString());
      if (lat == null || lng == null) continue;
      final distance = Geolocator.distanceBetween(
        position.latitude,
        position.longitude,
        lat,
        lng,
      );
      final radius = (workplace['radiusMeters'] as num?)?.toDouble() ?? 180;
      if (distance <= radius && distance < nearest) {
        nearest = distance;
        entered = workplace;
      }
    }

    final workplaceId = entered?['id']?.toString();
    final key = workplaceId == null ? 'OFFSITE' : 'AT_WORK:$workplaceId';
    if (_lastPresence == key) return;
    try {
      await api.post('/api/v1/doctor/workplace-presence', body: {
        'status': workplaceId == null ? 'OFFSITE' : 'AT_WORK',
        'workplaceId': workplaceId,
      });
      _lastPresence = key;
    } catch (_) {
      // Keep the previous value so the next location update retries delivery.
    }
  }

  Future<void> _sendOffsite() async {
    if (_lastPresence == 'OFFSITE') return;
    try {
      await api.post('/api/v1/doctor/workplace-presence', body: {
        'status': 'OFFSITE',
        'workplaceId': null,
      });
      _lastPresence = 'OFFSITE';
    } catch (_) {
      // A failed request is retried on the next lifecycle/location event.
    }
  }

  /// Stop monitoring before logout so the API client remains available for OFFSITE.
  Future<void> stop() async {
    _consented = false;
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
    await _subscription?.cancel();
    _subscription = null;
    await _sendOffsite();
    await clearNativeBackground();
  }

  Future<void> dispose() async {
    _consented = false;
    if (_observingLifecycle) {
      WidgetsBinding.instance.removeObserver(this);
      _observingLifecycle = false;
    }
    await _subscription?.cancel();
    _subscription = null;
  }
}
