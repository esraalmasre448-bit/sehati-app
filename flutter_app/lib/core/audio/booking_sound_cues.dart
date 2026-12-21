import 'dart:async';
import 'package:flutter/services.dart';

/// Distinct foreground booking cues built from platform system sounds.
class BookingSoundCues {
  static final Set<String> _playedNotificationIds = <String>{};
  static List<SystemSoundType> patternFor(String key) => switch (key) {
    'booking_created' => const [SystemSoundType.click],
    'booking_accepted' => const [SystemSoundType.alert, SystemSoundType.click],
    'doctor_new_booking_request' => const [SystemSoundType.alert, SystemSoundType.alert, SystemSoundType.click],
    _ => const <SystemSoundType>[],
  };
  static Future<void> play(String key) async {
    final pattern=patternFor(key);
    for(var i=0;i<pattern.length;i++){await SystemSound.play(pattern[i]);if(i+1<pattern.length)await Future<void>.delayed(const Duration(milliseconds:140));}
  }
  static void playNotificationOnce(String id,String key){if(id.isEmpty||!_playedNotificationIds.add(id))return;unawaited(play(key));}
}
