import '../core/api/api_client.dart';

/// REST-backed data boundary. Firebase is intentionally not used here.
class SehatiData {
  static final ApiClient _api = ApiClient();
  static Stream<List<Map<String,dynamic>>> doctors({String query='',String specialty=''}) async* {
    final result=await _api.get('/api/v1/doctors',query:{if(query.trim().isNotEmpty)'query':query.trim(),if(specialty.trim().isNotEmpty)'specialty':specialty.trim()});
    yield _items(result);
  }
  static Stream<Map<String,dynamic>?> health() async* {
    final result=await _api.get('/api/v1/health-profile');
    final profile=result['profile'];
    if(profile is Map<String,dynamic>){final data=profile['data'] is Map?Map<String,dynamic>.from(profile['data']):<String,dynamic>{};yield {...profile,'emergencyContact':data['emergencyContact']??''};}else{yield null;}
  }
  static Future<void> saveHealth(Map<String,dynamic> value) async {await _api.put('/api/v1/health-profile',body:value);}
  static Stream<List<Map<String,dynamic>>> patientAppointments() async* {yield _items(await _api.get('/api/v1/appointments'));}
  static Stream<List<Map<String,dynamic>>> prescriptions() async* {yield _items(await _api.get('/api/v1/prescriptions'));}
  static Stream<List<Map<String,dynamic>>> medications() async* {yield _items(await _api.get('/api/v1/medication-plans'));}
  static Stream<List<Map<String,dynamic>>> conversations() async* {yield const <Map<String,dynamic>>[];}
  static List<Map<String,dynamic>> _items(Map<String,dynamic> result){final value=result['items'];if(value is! List)return const [];return value.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();}
}
