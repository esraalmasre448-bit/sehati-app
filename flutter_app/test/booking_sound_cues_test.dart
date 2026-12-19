import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/audio/booking_sound_cues.dart';

void main() {
 test('booking events have distinct sound patterns', () {
  final created=BookingSoundCues.patternFor('booking_created');
  final accepted=BookingSoundCues.patternFor('booking_accepted');
  final doctorRequest=BookingSoundCues.patternFor('doctor_new_booking_request');
  expect(created,[SystemSoundType.click]);
  expect(accepted,[SystemSoundType.alert,SystemSoundType.click]);
  expect(doctorRequest,[SystemSoundType.alert,SystemSoundType.alert,SystemSoundType.click]);
  expect({created.join(','),accepted.join(','),doctorRequest.join(',')}.length,3);
 });
}
