/// Appends a speech-recognition result without losing text already entered.
String appendArabicTranscript(String existing, String recognized) {
  final addition = recognized.trim();
  if (addition.isEmpty) return existing;
  final current = existing.trimRight();
  if (current.isEmpty) return addition;
  if (current == addition || current.endsWith(addition)) return existing;
  return '$current\n$addition';
}
