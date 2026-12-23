import 'dart:async';
import '../../data/sehati_data.dart';

/// Shares one authenticated SSE connection across every screen in the active session.
class NotificationEventHub {
  NotificationEventHub(this._source);

  final Stream<Map<String, dynamic>> Function() _source;
  final StreamController<Map<String, dynamic>> _events =
      StreamController<Map<String, dynamic>>.broadcast();
  StreamSubscription<Map<String, dynamic>>? _subscription;

  Stream<Map<String, dynamic>> get events => _events.stream;
  bool get isRunning => _subscription != null;

  void start() {
    if (_subscription != null) return;
    _subscription = _source().listen(
      _events.add,
      onError: _events.addError,
    );
  }

  Future<void> stop() async {
    final current = _subscription;
    _subscription = null;
    await current?.cancel();
  }
}

final NotificationEventHub notificationEventHub =
    NotificationEventHub(SehatiData.notificationEvents);
