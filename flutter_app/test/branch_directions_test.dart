import 'package:flutter_test/flutter_test.dart';
import 'package:sehati_app/core/maps/branch_directions.dart';

void main() {
  group('branchDirectionsUri', () {
    test('prefers mapUrl over coordinates and address', () {
      final uri = branchDirectionsUri({
        'mapUrl': 'https://maps.example.com/clinic',
        'latitude': 24.7,
        'longitude': 46.7,
        'address': 'شارع الصحة',
      });

      expect(uri, Uri.parse('https://maps.example.com/clinic'));
    });

    test('adds https to a bare map link', () {
      final uri = branchDirectionsUri({'mapUrl': 'maps.example.com/clinic'});

      expect(uri, Uri.parse('https://maps.example.com/clinic'));
    });

    test('accepts http map links with dotted hosts', () {
      final uri = branchDirectionsUri({'mapUrl': 'http://maps.example.com'});

      expect(uri, Uri.parse('http://maps.example.com'));
    });

    test('rejects unsupported or invalid map links and uses coordinates', () {
      for (final mapUrl in [
        'javascript:alert(1)',
        'tel:+123456789',
        'ftp://maps.example.com/clinic',
        'not a valid link',
        'https://localhost/clinic',
      ]) {
        final uri = branchDirectionsUri({
          'mapUrl': mapUrl,
          'latitude': 24.7,
          'longitude': 46.7,
        });

        expect(uri?.queryParameters['destination'], '24.7,46.7', reason: mapUrl);
      }
    });

    test('uses snake_case map_url', () {
      final uri = branchDirectionsUri({'map_url': 'https://maps.example.com'});

      expect(uri, Uri.parse('https://maps.example.com'));
    });

    test('uses address and city for invalid coordinates', () {
      for (final coordinates in [
        {'latitude': 91, 'longitude': 46},
        {'latitude': 24, 'longitude': 181},
        {'latitude': 0, 'longitude': 0},
        {'latitude': 'north', 'longitude': 46},
      ]) {
        final uri = branchDirectionsUri({
          ...coordinates,
          'address': 'شارع الصحة',
          'city': 'الرياض',
        });

        expect(uri?.queryParameters['destination'], 'شارع الصحة، الرياض');
      }
    });

    test('returns null when no location is usable', () {
      expect(branchDirectionsUri({}), isNull);
      expect(
        branchDirectionsUri({'latitude': 0, 'longitude': 0}),
        isNull,
      );
    });
  });
}
