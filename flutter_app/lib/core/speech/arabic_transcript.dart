/// Appends a speech-recognition result without losing text already entered.
String appendArabicTranscript(String existing, String recognized) {
  final addition = recognized.trim();
  if (addition.isEmpty) return existing;
  final current = existing.trimRight();
  if (current.isEmpty) return addition;
  if (current == addition || current.endsWith(addition)) return existing;
  return '$current\n$addition';
}


/// Chooses an installed Arabic speech locale, preferring a regional variant.
String? selectArabicSpeechLocale(Iterable<String> localeIds) {
  final locales = localeIds
      .map((id) => id.trim())
      .where((id) => id.toLowerCase() == 'ar' ||
          id.toLowerCase().startsWith('ar_') ||
          id.toLowerCase().startsWith('ar-'))
      .toList();
  if (locales.isEmpty) return null;
  return locales.firstWhere(
    (id) => id.toLowerCase() != 'ar',
    orElse: () => locales.first,
  );
}
