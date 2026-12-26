import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'api_config.dart';

/// Shared HTTP client with secure storage and one-time refresh-token rotation.
class ApiClient {
  ApiClient({http.Client? client,FlutterSecureStorage? storage})
      :_client=client??http.Client(),_storage=storage??const FlutterSecureStorage();
  static const _tokenKey='sehati_access_token',_refreshKey='sehati_refresh_token';
  static Future<bool>? _refreshInFlight;
  static const MethodChannel _workplaceChannel = MethodChannel('com.sehati.app/workplace_geofences');
  final http.Client _client;
  final FlutterSecureStorage _storage;
  Future<void> saveAccessToken(String token)=>_storage.write(key:_tokenKey,value:token);
  Future<void> saveRefreshToken(String token)=>_storage.write(key:_refreshKey,value:token);
  Future<String?> readAccessToken()=>_storage.read(key:_tokenKey);
  Future<String?> readRefreshToken()=>_storage.read(key:_refreshKey);
  Future<void> clearSession()async{await _storage.delete(key:_tokenKey);await _storage.delete(key:_refreshKey);}
  Future<Map<String,dynamic>> get(String path,{Map<String,String>? query,bool auth=true})=>_send('GET',path,query:query,auth:auth);
  Future<Map<String,dynamic>> post(String path,{Map<String,dynamic>? body,bool auth=true})=>_send('POST',path,body:body,auth:auth);
  Future<Map<String,dynamic>> put(String path,{Map<String,dynamic>? body,bool auth=true})=>_send('PUT',path,body:body,auth:auth);
  Future<Map<String,dynamic>> patch(String path,{Map<String,dynamic>? body,bool auth=true})=>_send('PATCH',path,body:body,auth:auth);
  Future<Map<String,dynamic>> delete(String path,{Map<String,dynamic>? body,Map<String,String>? query,bool auth=true})=>_send('DELETE',path,query:query,body:body,auth:auth);
  Future<void> putBytes(String url,List<int> bytes,String mimeType)async{
    final uri=Uri.tryParse(url);
    if(uri==null||uri.scheme!='https'||uri.host.isEmpty)throw const ApiException(400,'INVALID_UPLOAD_URL','رابط رفع الملف غير آمن.');
    try{
      final request=http.Request('PUT',uri)..headers['Content-Type']=mimeType..bodyBytes=bytes;
      final streamed=await _client.send(request).timeout(const Duration(seconds:60));
      final response=await http.Response.fromStream(streamed);
      if(response.statusCode<200||response.statusCode>=300)throw ApiException(response.statusCode,'UPLOAD_FAILED','فشل رفع الملف إلى التخزين الآمن.');
    }on TimeoutException{throw const ApiException(0,'UPLOAD_TIMEOUT','انتهت مهلة رفع الملف.');}
    on ApiException{rethrow;}
    catch(_){throw const ApiException(0,'UPLOAD_NETWORK_ERROR','تعذر رفع الملف.');}
  }

  /// Authenticated server-sent events. Reconnects while the caller remains subscribed.
  Stream<Map<String,dynamic>> notificationEvents() async* {
    while (true) {
      try {
        final token=await readAccessToken();
        if(token==null||token.isEmpty)return;
        final request=http.Request('GET',ApiConfig.endpoint('/api/v1/notifications/stream'))
          ..headers.addAll({'Accept':'text/event-stream','Cache-Control':'no-cache','Authorization':'Bearer $token'});
        final response=await _client.send(request).timeout(const Duration(seconds:20));
        if(response.statusCode==401){
          if(await _refreshSession())continue;
          return;
        }
        if(response.statusCode!=200){
          await response.stream.drain();
          throw ApiException(response.statusCode,'NOTIFICATION_STREAM_FAILED','تعذر الاتصال بتحديثات الإشعارات.');
        }
        var eventName='';
        final dataLines=<String>[];
        await for(final line in response.stream.transform(utf8.decoder).transform(const LineSplitter())){
          if(line.isEmpty){
            if(eventName=='ready'){
              yield <String,dynamic>{'_event':'ready'};
            }else if(eventName=='notification'&&dataLines.isNotEmpty){
              try{
                final decoded=jsonDecode(dataLines.join('\n'));
                if(decoded is Map<String,dynamic>)yield decoded;
              }catch(_){}
            }
            eventName='';
            dataLines.clear();
          }else if(line.startsWith('event:')){
            eventName=line.substring(6).trim();
          }else if(line.startsWith('data:')){
            dataLines.add(line.substring(5).trimLeft());
          }
        }
      }catch(_){}
      await Future<void>.delayed(const Duration(seconds:2));
    }
  }

  Future<bool> _refreshSession()async{
    final pending=_refreshInFlight;if(pending!=null)return pending;
    final operation=_performRefresh();_refreshInFlight=operation;
    try{return await operation;}finally{if(identical(_refreshInFlight,operation))_refreshInFlight=null;}
  }
  Future<bool> _performRefresh()async{
    final refresh=await readRefreshToken();if(refresh==null||refresh.isEmpty)return false;
    try{
      final request=http.Request('POST',ApiConfig.endpoint('/api/v1/auth/refresh'))
        ..headers.addAll({'Accept':'application/json','Content-Type':'application/json; charset=utf-8'})
        ..body=jsonEncode({'refreshToken':refresh});
      final streamed=await _client.send(request).timeout(const Duration(seconds:20));
      final response=await http.Response.fromStream(streamed);
      if(response.statusCode<200||response.statusCode>=300){await clearSession();return false;}
      final data=jsonDecode(response.body) as Map<String,dynamic>;
      final access=data['accessToken'],rotated=data['refreshToken'];
      if(access is! String||rotated is! String||access.isEmpty||rotated.isEmpty){await clearSession();return false;}
      await saveAccessToken(access);await saveRefreshToken(rotated);
      await _syncNativeWorkplaceCredentials(access, rotated);
      return true;
    }catch(_){return false;}
  }


  Future<void> _syncNativeWorkplaceCredentials(String access, String refresh) async {
    if (defaultTargetPlatform != TargetPlatform.android || !ApiConfig.isConfigured) return;
    try {
      await _workplaceChannel.invokeMethod<void>('refreshCredentials', {
        'accessToken': access,
        'refreshToken': refresh,
        'baseUrl': ApiConfig.baseUrl,
      });
    } catch (_) {
      // The native channel is optional outside an Android build with workplace geofencing.
    }
  }

  Future<Map<String,dynamic>> _send(String method,String path,{Map<String,String>? query,Map<String,dynamic>? body,required bool auth,bool allowRefresh=true})async{
    final uri=ApiConfig.endpoint(path,query);
    final headers=<String,String>{'Accept':'application/json','Content-Type':'application/json; charset=utf-8'};
    if(auth){final token=await readAccessToken();if(token==null||token.isEmpty)throw const ApiException(401,'UNAUTHENTICATED','يلزم تسجيل الدخول.');headers['Authorization']='Bearer $token';}
    try{
      final request=http.Request(method,uri)..headers.addAll(headers);
      if(body!=null)request.body=jsonEncode(body);
      final streamed=await _client.send(request).timeout(const Duration(seconds:30));
      final response=await http.Response.fromStream(streamed);
      Map<String,dynamic> data={};
      if(response.body.trim().isNotEmpty){final decoded=jsonDecode(response.body);if(decoded is Map<String,dynamic>)data=decoded;else data={'data':decoded};}
      if(response.statusCode==401&&auth&&allowRefresh&&!path.endsWith('/auth/refresh')){
        if(await _refreshSession()){return await _send(method,path,query:query,body:body,auth:auth,allowRefresh:false);}
      }
      if(response.statusCode<200||response.statusCode>=300)throw ApiException(response.statusCode,data['error']?.toString()??'HTTP_ERROR',data['message']?.toString()??'تعذر تنفيذ الطلب.');
      return data;
    }on TimeoutException{throw const ApiException(0,'TIMEOUT','انتهت مهلة الاتصال بالخادم. تحقق من الشبكة وحاول مجدداً.');}
    on HandshakeException{throw const ApiException(0,'TLS_ERROR','تعذر إنشاء اتصال TLS آمن مع الخادم. تحقق من شهادة الاتصال أو إعدادات الشبكة.');}
    on SocketException{throw const ApiException(0,'NETWORK_ERROR','تعذر الوصول إلى الخادم عبر الشبكة. تحقق من الإنترنت أو عنوان الخادم.');}
    on ApiConfigurationException{rethrow;}
    on ApiException{rethrow;}
    catch(_){throw const ApiException(0,'NETWORK_ERROR','تعذر الاتصال بالخادم بسبب خطأ في الشبكة.');}
  }
  void close()=>_client.close();
}
class ApiException implements Exception{
 const ApiException(this.statusCode,this.code,this.message);
 final int statusCode;final String code;final String message;
 @override String toString()=>'ApiException($statusCode, $code): $message';
}
