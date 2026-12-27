import '../core/api/api_client.dart';

/// Authentication adapter for the first-party Sehati API.
class AuthRepository {
  AuthRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final result = await _api.post('/api/v1/auth/login', auth: false, body: {
      'email': email.trim(),
      'password': password,
    });
    await _persistToken(result);
    return _userFrom(result);
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String accountType,
    String? specialtyId,
  }) async {
    final result = await _api.post('/api/v1/auth/register', auth: false, body: {
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone.trim(),
      'password': password,
      'accountType': accountType,
      if (specialtyId != null) 'specialtyId': specialtyId,
    });
    await _persistToken(result);
    return _userFrom(result);
  }

  Future<void> requestEmailVerification({required String email}) async {
    await _api.post('/api/v1/auth/request-email-verification', auth: false, body: {'email': email.trim()});
  }

  Future<Map<String,dynamic>> verifyEmail({required String email, required String code}) async {
    final result=await _api.post('/api/v1/auth/verify-email',auth:false,body:{'email':email.trim(),'code':code.trim()});
    await _persistToken(result);
    return _userFrom(result);
  }

  Future<void> forgotPassword({required String email}) async {
    await _api.post('/api/v1/auth/forgot-password',
        auth: false, body: {'email': email.trim()});
  }

  Future<Map<String, dynamic>> currentUser() async {
    final result = await _api.get('/api/v1/auth/me');
    return _userFrom(result);
  }

  Future<void> resetPassword({required String email,required String code,required String newPassword}) async {
    await _api.post('/api/v1/auth/reset-password',auth:false,body:{'email':email.trim(),'code':code.trim(),'newPassword':newPassword});
  }

  Future<void> logout() async {
    try {
      await _api.post('/api/v1/auth/logout');
    } finally {
      await _api.clearSession();
    }
  }

  Future<void> _persistToken(Map<String, dynamic> result) async {
    final token = result['accessToken'] ?? result['access_token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException(502, 'INVALID_AUTH_RESPONSE',
          'استجابة تسجيل الدخول لا تحتوي رمز جلسة صالحاً.');
    }
    await _api.saveAccessToken(token);
    final refresh = result['refreshToken'];
    if (refresh is String && refresh.isNotEmpty) await _api.saveRefreshToken(refresh);
  }

  Map<String, dynamic> _userFrom(Map<String, dynamic> result) {
    final user = result['user'] ?? result['data'];
    if (user is Map<String, dynamic>) return user;
    return result;
  }
}
