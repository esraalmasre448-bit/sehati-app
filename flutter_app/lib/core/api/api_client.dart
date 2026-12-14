import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

/// Shared HTTP client. Feature repositories should use this boundary.
class ApiClient {
  ApiClient({http.Client? client, FlutterSecureStorage? storage})
      : _client = client ?? http.Client(),
        _storage = storage ?? const FlutterSecureStorage();
  static const _tokenKey = 'sehati_access_token';
  final http.Client _client;
  final FlutterSecureStorage _storage;
  Future<void> saveAccessToken(String token) => _storage.write(key: _tokenKey, value: token);
  Future<String?> readAccessToken() => _storage.read(key: _tokenKey);
  Future<void> clearSession() => _storage.delete(key: _tokenKey);
  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query, bool auth = true}) => _send('GET', path, query: query, auth: auth);
  Future<Map<String, dynamic>> post(String path, {Map<String, dynamic>? body, bool auth = true}) => _send('POST', path, body: body, auth: auth);
  Future<Map<String, dynamic>> put(String path, {Map<String, dynamic>? body, bool auth = true}) => _send('PUT', path, body: body, auth: auth);
  Future<Map<String, dynamic>> patch(String path, {Map<String, dynamic>? body, bool auth = true}) => _send('PATCH', path, body: body, auth: auth);
  Future<Map<String, dynamic>> delete(String path, {Map<String, dynamic>? body, bool auth = true}) => _send('DELETE', path, body: body, auth: auth);
  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, String>? query, Map<String, dynamic>? body, required bool auth}) async {
    final uri = ApiConfig.endpoint(path, query);
    final headers = <String, String>{'Accept': 'application/json', 'Content-Type': 'application/json; charset=utf-8'};
    if (auth) {
      final token = await readAccessToken();
      if (token == null || token.isEmpty) throw const ApiException(401, 'UNAUTHENTICATED', 'يلزم تسجيل الدخول.');
      headers['Authorization'] = 'Bearer ' + token;
    }
    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await _client.send(request).timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed);
      Map<String, dynamic> data = {};
      if (response.body.trim().isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) data = decoded;
        else data = {'data': decoded};
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, data['error']?.toString() ?? 'HTTP_ERROR', data['message']?.toString() ?? 'تعذر تنفيذ الطلب.');
      }
      return data;
    } on TimeoutException {
      throw const ApiException(0, 'TIMEOUT', 'انتهت مهلة الاتصال بالخادم.');
    } on ApiConfigurationException {
      rethrow;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(0, 'NETWORK_ERROR', 'تعذر الاتصال بخادم صحتي.');
    }
  }
  void close() => _client.close();
}
class ApiException implements Exception {
  const ApiException(this.statusCode, this.code, this.message);
  final int statusCode;
  final String code;
  final String message;
  @override String toString() => 'ApiException(' + statusCode.toString() + ', ' + code + '): ' + message;
}
