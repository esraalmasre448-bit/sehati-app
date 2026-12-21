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
}
