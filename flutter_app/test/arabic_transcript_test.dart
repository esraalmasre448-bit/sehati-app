import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/speech/arabic_transcript.dart';

void main() {
  test('appends recognized Arabic while preserving manually entered text', () {
    expect(appendArabicTranscript('تعليمات سابقة', 'تناول الدواء بعد الطعام'),
        'تعليمات سابقة\nتناول الدواء بعد الطعام');
  });

  test('does not append empty or repeated final speech results', () {
    expect(appendArabicTranscript('النص الموجود', '  '), 'النص الموجود');
    expect(appendArabicTranscript('النص الموجود', 'النص الموجود'),
        'النص الموجود');
  });

  test('starts cleanly when the field is empty', () {
    expect(appendArabicTranscript('', 'طلب تحليل دم'), 'طلب تحليل دم');
  });
  test('selects an installed regional Arabic locale', () {
    expect(selectArabicSpeechLocale(['en_US', 'ar_SA', 'fr_FR']), 'ar_SA');
  });

  test('falls back to generic Arabic when no regional locale is installed', () {
    expect(selectArabicSpeechLocale(['en_US', 'ar', 'fr_FR']), 'ar');
  });

  test('reports no Arabic locale when none is installed', () {
    expect(selectArabicSpeechLocale(['en_US', 'fr_FR']), isNull);
  });
}
