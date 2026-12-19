import 'dart:async';
import 'package:geolocator/geolocator.dart';
import '../../core/api/api_client.dart';

/// Foreground-only geofence monitoring. It never uploads raw coordinates or route history.
class WorkplaceGeofenceMonitor {
  WorkplaceGeofenceMonitor(this.api);
  final ApiClient api;
  StreamSubscription<Position>? _subscription;
  List<Map<String,dynamic>> _workplaces = [];
  String? _lastPresence;
  bool _starting = false;

  Future<bool> hasConfiguredWorkplaces() async {
    final result = await api.get('/api/v1/doctor/workplaces');
    final rows = result['items'];
    _workplaces = rows is List
      ? rows.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).where((e) => e['isEnabled'] != false).toList()
      : [];
    return _workplaces.isNotEmpty;
  }

  Future<void> start() async {
    if (_starting || _subscription != null) return;
    _starting = true;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
      if (_workplaces.isEmpty) await hasConfiguredWorkplaces();
      if (_workplaces.isEmpty) return;
      _subscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 25),
      ).listen(_onPosition, onError: (_) {});
    } finally { _starting = false; }
  }

  Future<void> _onPosition(Position position) async {
    Map<String,dynamic>? entered;
    var nearest = double.infinity;
    for (final workplace in _workplaces) {
      final lat = double.tryParse(workplace['latitude'].toString());
      final lng = double.tryParse(workplace['longitude'].toString());
      if (lat == null || lng == null) continue;
      final distance = Geolocator.distanceBetween(position.latitude, position.longitude, lat, lng);
      final radius = (workplace['radiusMeters'] as num?)?.toDouble() ?? 180;
      if (distance <= radius && distance < nearest) { nearest = distance; entered = workplace; }
    }
    final workplaceId = entered?['id']?.toString();
    final key = workplaceId == null ? 'OFFSITE' : 'AT_WORK:' + workplaceId;
    if (_lastPresence == key) return;
    try {
      await api.post('/api/v1/doctor/workplace-presence', body: {
        'status': workplaceId == null ? 'OFFSITE' : 'AT_WORK',
        'workplaceId': workplaceId,
      });
      _lastPresence = key;
    } catch (_) {}
  }

  Future<void> dispose() async { await _subscription?.cancel(); _subscription = null; }
}
