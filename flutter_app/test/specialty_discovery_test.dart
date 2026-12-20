import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/data/specialty_catalog.dart';
import 'package:sehati_app/data/specialty_discovery.dart';

void main() {
  group('specialty discovery', () {
    test('keeps all specialties and puts the requested twelve first', () {
      final result = discoverSpecialties(query: '', filter: 'all',
        popularOrder: const [], nearbyOrder: const []);
      expect(result.length, specialtyCatalog.length);
      expect(result.take(12).map((e) => e.name).toList(), featuredSpecialtyNames);
      expect(result.take(12).map(specialtyDisplayName).toList(), [
        'طب الصدرية', 'القلب', 'الأعصاب', 'العظام', 'الجلدية',
        'الجهاز الهضمي', 'الكلى والمسالك', 'الأطفال',
        'النسائية والتوليد', 'الأورام', 'الغدد الصماء', 'الطب الباطني',
      ]);
    });

    test('normalizes Arabic letters, diacritics and spaces', () {
      expect(normalizeSpecialtyQuery('آلامُ القَلْب'), 'الامالقلب');
      expect(normalizeSpecialtyQuery('جلديّة'), 'جلديه');
      expect(normalizeSpecialtyQuery('الأعصاب'), 'الاعصاب');
      expect(normalizeSpecialtyQuery('حديثي الولادة'), 'حديثي الولاده');
      expect(normalizeSpecialtyQuery('على  الهدى'), 'عليالهدي');
    });

    test('search matches normalized names and aliases', () {
      final result = discoverSpecialties(query: 'طب الاطفال', filter: 'all',
        popularOrder: const [], nearbyOrder: const []);
      expect(result.map((e) => e.name), contains('طب الأطفال'));
    });

    test('all filter chips produce distinct ordered result sets', () {
      final all = discoverSpecialties(query: '', filter: 'all',
        popularOrder: const [], nearbyOrder: const []);
      final popular = discoverSpecialties(query: '', filter: 'popular',
        popularOrder: const ['قلبية', 'صدرية'], nearbyOrder: const []);
      final nearby = discoverSpecialties(query: '', filter: 'nearby',
        popularOrder: const [], nearbyOrder: const ['جلدية', 'أعصاب']);
      final children = discoverSpecialties(query: '', filter: 'children',
        popularOrder: const [], nearbyOrder: const []);
      expect(all.length, greaterThan(12));
      expect(popular.map((e) => e.name).toList(), ['قلبية', 'صدرية']);
      expect(nearby.map((e) => e.name).toList(), ['جلدية', 'أعصاب']);
      expect(children, isNotEmpty);
      expect(children.map((e) => e.name), containsAll([
        'طب الأطفال', 'حديثي الولادة', 'طب الأم والجنين',
      ]));
    });
  });
}
