Uri? branchDirectionsUri(Map<String, dynamic> branch) {
  final mapUrl = (branch['mapUrl'] ?? branch['map_url'] ?? '').toString().trim();
  if (mapUrl.isNotEmpty) {
    final hasScheme =
        RegExp(r'^[A-Za-z][A-Za-z0-9+.-]*:').hasMatch(mapUrl);
    final candidate = hasScheme ? mapUrl : 'https://$mapUrl';
    final uri = Uri.tryParse(candidate);
    if (uri != null &&
        (uri.scheme.toLowerCase() == 'http' ||
            uri.scheme.toLowerCase() == 'https') &&
        uri.host.contains('.')) {
      return uri;
    }
  }

  final latitude = double.tryParse('${branch['latitude'] ?? ''}');
  final longitude = double.tryParse('${branch['longitude'] ?? ''}');
  if (latitude != null &&
      longitude != null &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      (latitude != 0 || longitude != 0)) {
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '$latitude,$longitude',
    });
  }

  final address = (branch['address'] ?? '').toString().trim();
  final city = (branch['city'] ?? '').toString().trim();
  final destination =
      [address, city].where((part) => part.isNotEmpty).join('، ');
  if (destination.isNotEmpty) {
    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': destination,
    });
  }

  return null;
}
