import '../core/api/api_client.dart';

/// REST-backed data boundary. Firebase is intentionally not used here.
class SehatiData {
  static final ApiClient _api=ApiClient();
  static Future<Map<String,dynamic>> currentUser()async{final r=await _api.get('/api/v1/auth/me');return r['user'] is Map<String,dynamic>?Map<String,dynamic>.from(r['user']):<String,dynamic>{};}
  static Future<List<Map<String,dynamic>>> emergencyDoctors()async=>_items(await _api.get('/api/v1/emergency/doctors'));
  static Stream<List<Map<String,dynamic>>> doctors({String query='',String specialty=''})async*{
    final r=await _api.get('/api/v1/doctors',query:{if(query.trim().isNotEmpty)'query':query.trim(),if(specialty.trim().isNotEmpty)'specialty':specialty.trim()});yield _items(r);
  }
  static Stream<Map<String,dynamic>?> health()async*{
    final r=await _api.get('/api/v1/health-profile');final p=r['profile'];
    if(p is Map<String,dynamic>){final d=p['data'] is Map?Map<String,dynamic>.from(p['data']):<String,dynamic>{};yield {...p,'emergencyContact':d['emergencyContact']??''};}else{yield null;}
  }
  static Future<void> saveHealth(Map<String,dynamic> v)async{await _api.put('/api/v1/health-profile',body:v);}
  static Stream<List<Map<String,dynamic>>> patientAppointments()async*{yield _items(await _api.get('/api/v1/appointments'));}
  static Future<void> cancelAppointment(String id)async{await _api.patch('/api/v1/appointments/$id/cancel');}
  static Future<Map<String,dynamic>> queueStatus(String id)async{final r=await _api.get('/api/v1/appointments/$id/queue-status');return r['item'] is Map<String,dynamic>?Map<String,dynamic>.from(r['item']):<String,dynamic>{};}
  static Stream<List<Map<String,dynamic>>> prescriptions()async*{yield _items(await _api.get('/api/v1/prescriptions'));}
  static Stream<List<Map<String,dynamic>>> medications()async*{yield _items(await _api.get('/api/v1/medication-plans'));}
  static Stream<List<Map<String,dynamic>>> conversations()async*{yield _items(await _api.get('/api/v1/conversations'));}
  static Future<Map<String,dynamic>> createConversation({required String doctorId,String? patientId,String? appointmentId})async=>
    _api.post('/api/v1/conversations',body:{'doctorId':doctorId,if(patientId!=null)'patientId':patientId,if(appointmentId!=null)'appointmentId':appointmentId});
  static Future<List<Map<String,dynamic>>> messages(String id)async=>_items(await _api.get('/api/v1/conversations/$id/messages'));
  static Future<void> sendMessage(String id,String body)async{await _api.post('/api/v1/conversations/$id/messages',body:{'body':body});}
  static Stream<List<Map<String,dynamic>>> notifications()async*{yield _items(await _api.get('/api/v1/notifications'));}
  static Stream<Map<String,dynamic>> notificationEvents()=>_api.notificationEvents();
  static Future<void> markNotificationRead(String id)async{await _api.patch('/api/v1/notifications/$id/read');}
  static Future<List<Map<String,dynamic>>> favorites()async=>_items(await _api.get('/api/v1/favorites'));
  static Future<void> addFavorite(String id)async{await _api.post('/api/v1/favorites/$id');}
  static Future<void> removeFavorite(String id)async{await _api.delete('/api/v1/favorites/$id');}
  static Future<List<Map<String,dynamic>>> visitSummaries()async=>_items(await _api.get('/api/v1/visit-summaries'));
  static List<Map<String,dynamic>> _items(Map<String,dynamic> r){final v=r['items'];if(v is! List)return const [];return v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();}
}
