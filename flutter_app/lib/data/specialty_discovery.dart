import 'specialty_catalog.dart';

const featuredSpecialtyNames = <String>[
  'صدرية', 'قلبية', 'أعصاب', 'عظمية ومفاصل', 'جلدية', 'جهاز هضمي',
  'كلية', 'طب الأطفال', 'نسائية وتوليد', 'أورام', 'غدد صماء وسكري', 'باطنية',
];

String normalizeSpecialtyQuery(String value) => value.toLowerCase()
    .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
    .replaceAll('ة', 'ه').replaceAll('ى', 'ي')
    .replaceAll(RegExp(r'[\s\u064B-\u065F\u0670]'), '');

List<SpecialtyInfo> discoverSpecialties({
  required String query,
  required String filter,
  required List<String> popularOrder,
  required List<String> nearbyOrder,
  List<SpecialtyInfo> catalog = specialtyCatalog,
}) {
  final q = normalizeSpecialtyQuery(query);
  final matches = catalog.where((item) => q.isEmpty ||
    normalizeSpecialtyQuery(item.name).contains(q) ||
    item.aliases.any((alias) => normalizeSpecialtyQuery(alias).contains(q))
  ).toList();

  if (filter == 'popular') {
    matches.removeWhere((item) => !popularOrder.contains(item.name));
    matches.sort((a,b) => popularOrder.indexOf(a.name).compareTo(popularOrder.indexOf(b.name)));
  } else if (filter == 'nearby') {
    matches.removeWhere((item) => !nearbyOrder.contains(item.name));
    matches.sort((a,b) => nearbyOrder.indexOf(a.name).compareTo(nearbyOrder.indexOf(b.name)));
  } else if (filter == 'children') {
    matches.removeWhere((item) {
      final name = normalizeSpecialtyQuery(item.name);
      final aliases = item.aliases.map(normalizeSpecialtyQuery);
      return !name.contains('اطفال') && !name.contains('حديثي الولاده') &&
        !name.contains('الاموالجنين') &&
        !aliases.any((alias) => alias.contains('اطفال') ||
          alias.contains('حديثي الولاده') || alias.contains('الاموالجنين'));
    });
  } else {
    final originalIndex = <String,int>{for (var i=0;i<catalog.length;i++) catalog[i].name:i};
    final featuredIndex = <String,int>{for (var i=0;i<featuredSpecialtyNames.length;i++) featuredSpecialtyNames[i]:i};
    matches.sort((a,b) {
      final rank = (featuredIndex[a.name] ?? 999).compareTo(featuredIndex[b.name] ?? 999);
      return rank != 0 ? rank : originalIndex[a.name]!.compareTo(originalIndex[b.name]!);
    });
  }
  return matches;
}

String specialtyDisplayName(SpecialtyInfo item) => switch (item.name) {
  'صدرية' => 'طب الصدرية',
  'قلبية' => 'القلب',
  'أعصاب' => 'الأعصاب',
  'عظمية ومفاصل' => 'العظام',
  'جلدية' => 'الجلدية',
  'جهاز هضمي' => 'الجهاز الهضمي',
  'كلية' => 'الكلى والمسالك',
  'طب الأطفال' => 'الأطفال',
  'نسائية وتوليد' => 'النسائية والتوليد',
  'أورام' => 'الأورام',
  'غدد صماء وسكري' => 'الغدد الصماء',
  'باطنية' => 'الطب الباطني',
  _ => item.name,
};
