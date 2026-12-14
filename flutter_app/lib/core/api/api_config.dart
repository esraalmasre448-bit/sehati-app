/// Runtime configuration for the future Sehati API server.
class ApiConfig {
  ApiConfig._();
  static const baseUrl = String.fromEnvironment('SEHATI_API_BASE_URL', defaultValue: '');
  static bool get isConfigured {
    final uri = Uri.tryParse(baseUrl.trim());
    return uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
  }
  static Uri endpoint(String path, [Map<String, String>? query]) {
    if (!isConfigured) throw const ApiConfigurationException('عنوان خادم صحتي غير مضبوط.');
    final normalized = path.startsWith('/') ? path : '/' + path;
    return Uri.parse(baseUrl).resolve(normalized).replace(queryParameters: query);
  }
}
class ApiConfigurationException implements Exception {
  const ApiConfigurationException(this.message);
  final String message;
  @override String toString() => message;
}
