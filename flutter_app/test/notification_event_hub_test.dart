import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/notifications/notification_event_hub.dart';

void main() {
  test('opens one source stream and broadcasts events to multiple screens', () async {
    final source = StreamController<Map<String, dynamic>>.broadcast();
    var opens = 0;
    final hub = NotificationEventHub(() {
      opens++;
      return source.stream;
    });
    final first = <Map<String, dynamic>>[];
    final second = <Map<String, dynamic>>[];
    final firstSub = hub.events.listen(first.add);
    final secondSub = hub.events.listen(second.add);

    hub.start();
    hub.start();
    source.add({'id': 'n-1', 'title': 'رسالة جديدة'});
    await Future<void>.delayed(Duration.zero);

    expect(opens, 1);
    expect(first, hasLength(1));
    expect(second, hasLength(1));
    expect(first.single['id'], 'n-1');

    await hub.stop();
    source.add({'id': 'n-2'});
    await Future<void>.delayed(Duration.zero);
    expect(first, hasLength(1));
    expect(hub.isRunning, isFalse);

    await firstSub.cancel();
    await secondSub.cancel();
    await source.close();
  });

  test('can restart the authenticated event source after a session boundary', () async {
    final sources = <StreamController<Map<String, dynamic>>>[];
    final hub = NotificationEventHub(() {
      final controller = StreamController<Map<String, dynamic>>.broadcast();
      sources.add(controller);
      return controller.stream;
    });
    final received = <Map<String, dynamic>>[];
    final sub = hub.events.listen(received.add);

    hub.start();
    sources.single.add({'id': 'session-one'});
    await Future<void>.delayed(Duration.zero);
    await hub.stop();

    hub.start();
    sources.last.add({'id': 'session-two'});
    await Future<void>.delayed(Duration.zero);

    expect(sources, hasLength(2));
    expect(received.map((event) => event['id']), ['session-one', 'session-two']);

    await hub.stop();
    await sub.cancel();
    for (final source in sources) {
      await source.close();
    }
  });
}
