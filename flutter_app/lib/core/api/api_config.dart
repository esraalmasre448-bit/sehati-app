import 'package:flutter/foundation.dart';

/// Runtime configuration for the Sehati API server.
class ApiConfig {
  ApiConfig._();
  static const baseUrl=String.fromEnvironment('SEHATI_API_BASE_URL',defaultValue:'');
  static bool get isConfigured {
    final uri=Uri.tryParse(baseUrl.trim());
    if(uri==null||uri.host.isEmpty)return false;
    if(uri.scheme=='https')return true;
    const localHosts={'localhost','127.0.0.1','10.0.2.2'};
    return !kReleaseMode&&uri.scheme=='http'&&localHosts.contains(uri.host);
  }
  static Uri endpoint(String path,[Map<String,String>? query]){
    if(!isConfigured)throw const ApiConfigurationException('عنوان خادم طريق صحتي غير مضبوط أو لا يستخدم اتصالاً آمناً.');
    final normalized=path.startsWith('/')?path:'/'+path;
    return Uri.parse(baseUrl).resolve(normalized).replace(queryParameters:query);
  }
}
class ApiConfigurationException implements Exception{
  const ApiConfigurationException(this.message);
  final String message;
  @override String toString()=>message;
}
