import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

@pragma('vm:entry-point')
void medicationReminderBackgroundResponse(NotificationResponse response) {
  unawaited(MedicationReminderService.handleNotificationResponse(response));
}

class MedicationReminderService {
 MedicationReminderService._();
 static final FlutterLocalNotificationsPlugin _plugin=FlutterLocalNotificationsPlugin();
 static Future<void>? _initializing;
 static const FlutterSecureStorage _storage=FlutterSecureStorage();
 static const String _plansKey='sehati_local_medication_plans';
 static const String _doseLogKey='sehati_medication_dose_log';

 static Future<void> initialize() {
  _initializing??=_initialize();
  return _initializing!;
 }
 static Future<void> _initialize()async{
  tzdata.initializeTimeZones();
  final zone=await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(zone));
  final actions=<DarwinNotificationAction>[
   DarwinNotificationAction.plain('taken','تم تناولها'),
   DarwinNotificationAction.plain('snooze','غفوة 10 دقائق'),
  ];
  final categories=<DarwinNotificationCategory>[
   DarwinNotificationCategory('medication_reminder',actions:actions),
  ];
  const android=AndroidInitializationSettings('@mipmap/ic_launcher');
  final darwin=DarwinInitializationSettings(
   requestAlertPermission:true,requestBadgePermission:true,requestSoundPermission:true,
   notificationCategories:categories,
  );
  await _plugin.initialize(
   InitializationSettings(android:android,iOS:darwin),
   onDidReceiveNotificationResponse:handleNotificationResponse,
   onDidReceiveBackgroundNotificationResponse:medicationReminderBackgroundResponse,
  );
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestExactAlarmsPermission();
 }

 static List<String> parseTimes(dynamic value) {
  final values=value is List ? value.map((e)=>e.toString()) : (value??'').toString().split(',');
  final valid=<String>[];
  for(final raw in values){
   final time=raw.trim();
   if(RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time)&&!valid.contains(time))valid.add(time);
  }
  return valid;
 }
 static DateTime? parseEndDate(String? endDate) {
  final value=endDate?.trim() ?? '';
  if(value.isEmpty)return null;
  final parts=value.split('-');
  if(parts.length!=3||parts[0].length!=4||parts[1].length!=2||parts[2].length!=2)return null;
  final year=int.tryParse(parts[0]),month=int.tryParse(parts[1]),day=int.tryParse(parts[2]);
  if(year==null||month==null||day==null)return null;
  final parsed=DateTime.utc(year,month,day);
  if(parsed.year!=year||parsed.month!=month||parsed.day!=day)return null;
  return parsed;
 }
 static bool isExpiredAt(String? endDate, DateTime now) {
  if(endDate==null||endDate.trim().isEmpty)return false;
  final parsed=parseEndDate(endDate);
  if(parsed==null)return true;
  return parsed.isBefore(DateTime.utc(now.year,now.month,now.day));
 }
 static bool isExpired(String? endDate) => isExpiredAt(endDate,DateTime.now());

 /// Deactivates expired (or malformed dated) plans and cancels their pending alerts.
 /// Called at startup and whenever the app resumes after a date/timezone change.
 static Future<int> expirePlans({DateTime? now}) async {
  final plans=await getPlans();
  var expired=0;
  var changed=false;
  final timestamp=(now??DateTime.now()).toIso8601String();
  for(final plan in plans){
   if(plan['active']!=true||plan['archived']==true)continue;
   final endDate=plan['endDate']?.toString();
   if(!isExpiredAt(endDate,now??DateTime.now()))continue;
   final id=plan['id']?.toString()??'';
   if(id.isNotEmpty)await cancel(id);
   plan['active']=false;
   plan['expired']=true;
   plan['expiredAt']=timestamp;
   expired++;
   changed=true;
  }
  if(changed)await _storage.write(key:_plansKey,value:jsonEncode(plans));
  return expired;
 }
 static Future<List<Map<String,dynamic>>> getPlans() async {
  final raw=await _storage.read(key:_plansKey);
  if(raw==null||raw.isEmpty)return <Map<String,dynamic>>[];
  try {
   final decoded=jsonDecode(raw);
   if(decoded is! List)return <Map<String,dynamic>>[];
   return decoded.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  } catch (_) { return <Map<String,dynamic>>[]; }
 }
 static Future<void> savePlan(Map<String,dynamic> plan) async {
  final plans=await getPlans();
  final id=plan['id'].toString();
  final index=plans.indexWhere((item)=>item['id'].toString()==id);
  if(index<0){plans.add(plan);}else{plans[index]={...plans[index],...plan};}
  await _storage.write(key:_plansKey,value:jsonEncode(plans));
 }
 static Future<void> removePlan(String id) async {
  await cancel(id);
  final plans=await getPlans();
  plans.removeWhere((item)=>item['id'].toString()==id);
  await _storage.write(key:_plansKey,value:jsonEncode(plans));
 }
 static int _stableId(String value){var hash=2166136261;for(final unit in value.codeUnits){hash^=unit;hash=(hash*16777619)&0x7fffffff;}return hash;}
 static Future<void> schedule({
  required String id, required String medicine, required String time,
  String dose='', List<String>? times, String? endDate,
 })async{
  await initialize();
  final parsed=parseTimes(times??time);
  if(id.isEmpty||medicine.trim().isEmpty||parsed.isEmpty)throw const FormatException('أدخل وقتاً صحيحاً بصيغة HH:mm.');
  await cancel(id);
  if(isExpired(endDate))return;
  for(final value in parsed){
   final parts=value.split(':');
   final hour=int.parse(parts[0]),minute=int.parse(parts[1]);
   final now=tz.TZDateTime.now(tz.local);
   var next=tz.TZDateTime(tz.local,now.year,now.month,now.day,hour,minute);
   if(!next.isAfter(now))next=next.add(const Duration(days:1));
   final key='$id|$value';
   final payload=jsonEncode({'id':id,'medicine':medicine,'dose':dose,'time':value,'endDate':endDate??''});
   try {
    await _plugin.zonedSchedule(
     _stableId(key),'حان موعد جرعتك 💊',dose.trim().isEmpty?medicine:'$medicine — $dose',next,
     _notificationDetails,
     androidScheduleMode:AndroidScheduleMode.exactAllowWhileIdle,
     uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
     matchDateTimeComponents:DateTimeComponents.time,
     payload:payload,
    );
   } catch (_) {
    await _plugin.zonedSchedule(
     _stableId(key),'حان موعد جرعتك 💊',dose.trim().isEmpty?medicine:'$medicine — $dose',next,
     _notificationDetails,
     androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
     uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
     matchDateTimeComponents:DateTimeComponents.time,
     payload:payload,
    );
   }
  }
 }
 static const NotificationDetails _notificationDetails=NotificationDetails(
  android:AndroidNotificationDetails(
   'sehati_medication_reminders','تذكير الأدوية',
   channelDescription:'تذكيرات مواعيد تناول الأدوية',
   importance:Importance.max,priority:Priority.high,
   category:AndroidNotificationCategory.reminder,
   actions:<AndroidNotificationAction>[
    AndroidNotificationAction('taken','تم تناولها',showsUserInterface:false,cancelNotification:true),
    AndroidNotificationAction('snooze','غفوة 10 دقائق',showsUserInterface:false,cancelNotification:true),
   ],
  ),
  iOS:DarwinNotificationDetails(
   presentAlert:true,presentBadge:true,presentSound:true,
   categoryIdentifier:'medication_reminder',
  ),
 );

 static Future<List<Map<String,dynamic>>> getDoseLog() async {
  final raw=await _storage.read(key:_doseLogKey);
  if(raw==null||raw.isEmpty)return <Map<String,dynamic>>[];
  try{final decoded=jsonDecode(raw);return decoded is List?decoded.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}catch(_){return <Map<String,dynamic>>[];}
 }
 static Future<void> _recordDose(Map<String,dynamic> data,String action) async {
  final logs=await getDoseLog();
  logs.insert(0,{'action':action,'medicine':data['medicine']??'','dose':data['dose']??'','time':data['time']??'','at':DateTime.now().toIso8601String()});
  if(logs.length>100)logs.removeRange(100,logs.length);
  await _storage.write(key:_doseLogKey,value:jsonEncode(logs));
 }
 static Future<void> handleNotificationResponse(NotificationResponse response) async {
  final action=response.actionId ?? '';
  if(action!='taken'&&action!='snooze')return;
  final raw=response.payload;
  if(raw==null||raw.isEmpty)return;
  Map<String,dynamic> data;
  try{data=Map<String,dynamic>.from(jsonDecode(raw) as Map);}catch(_){return;}
  if(isExpired(data['endDate']?.toString())){
   await cancel(data['id']?.toString()??'');
   return;
  }
  await _recordDose(data,action);
  if(action=='snooze'){
   await initialize();
   final id='${data['id']}|snooze|${DateTime.now().microsecondsSinceEpoch}';
   final when=tz.TZDateTime.now(tz.local).add(const Duration(minutes:10));
   await _plugin.zonedSchedule(
    _stableId(id),'تذكير مؤجل 💊','${data['medicine']??'الدواء'} — ${data['dose']??''}',
    when,_notificationDetails,
    androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
    uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
    payload:raw,
   );
  }
 }
 static Future<void> cancel(String id)async{
  await initialize();
  final plans=await getPlans();
  Map<String,dynamic>? plan;
  for(final item in plans){if(item['id'].toString()==id){plan=item;break;}}
  final values=parseTimes(plan?['times']??plan?['time']);
  if(values.isEmpty){await _plugin.cancel(_stableId(id));return;}
  for(final time in values){await _plugin.cancel(_stableId('$id|$time'));}
 }
}
).hasMatch(value))return null;
  final parts=value.split('-').map(int.parse).toList();
  final parsed=DateTime.utc(parts[0],parts[1],parts[2]);
  if(parsed.year!=parts[0]||parsed.month!=parts[1]||parsed.day!=parts[2])return null;
  return parsed;
 }
 static bool isExpiredAt(String? endDate, DateTime now) {
  if(endDate==null||endDate.trim().isEmpty)return false;
  final parsed=parseEndDate(endDate);
  if(parsed==null)return true;
  return parsed.isBefore(DateTime.utc(now.year,now.month,now.day));
 }
 static bool isExpired(String? endDate) => isExpiredAt(endDate,DateTime.now());

 /// Deactivates expired (or malformed dated) plans and cancels their pending alerts.
 /// Called at startup and whenever the app resumes after a date/timezone change.
 static Future<int> expirePlans({DateTime? now}) async {
  final plans=await getPlans();
  var expired=0;
  var changed=false;
  for(final plan in plans){
   if(plan['active']!=true||plan['archived']==true)continue;
   final endDate=plan['endDate']?.toString();
   if(!isExpiredAt(endDate,now??DateTime.now()))continue;
   final id=plan['id']?.toString()??'';
   if(id.isNotEmpty)await cancel(id);
   plan['active']=false;
   plan['expired']=true;
   plan['expiredAt']=(now??DateTime.now()).toIso8601String();
   expired++;
   changed=true;
  }
  if(changed)await _storage.write(key:_plansKey,value:jsonEncode(plans));
  return expired;
 }
 static Future<List<Map<String,dynamic>>> getPlans() async {
  final raw=await _storage.read(key:_plansKey);
  if(raw==null||raw.isEmpty)return <Map<String,dynamic>>[];
  try {
   final decoded=jsonDecode(raw);
   if(decoded is! List)return <Map<String,dynamic>>[];
   return decoded.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  } catch (_) { return <Map<String,dynamic>>[]; }
 }
 static Future<void> savePlan(Map<String,dynamic> plan) async {
  final plans=await getPlans();
  final id=plan['id'].toString();
  final index=plans.indexWhere((item)=>item['id'].toString()==id);
  if(index<0){plans.add(plan);}else{plans[index]={...plans[index],...plan};}
  await _storage.write(key:_plansKey,value:jsonEncode(plans));
 }
 static Future<void> removePlan(String id) async {
  await cancel(id);
  final plans=await getPlans();
  plans.removeWhere((item)=>item['id'].toString()==id);
  await _storage.write(key:_plansKey,value:jsonEncode(plans));
 }
 static int _stableId(String value){var hash=2166136261;for(final unit in value.codeUnits){hash^=unit;hash=(hash*16777619)&0x7fffffff;}return hash;}
 static Future<void> schedule({
  required String id, required String medicine, required String time,
  String dose='', List<String>? times, String? endDate,
 })async{
  await initialize();
  final parsed=parseTimes(times??time);
  if(id.isEmpty||medicine.trim().isEmpty||parsed.isEmpty)throw const FormatException('أدخل وقتاً صحيحاً بصيغة HH:mm.');
  await cancel(id);
  if(isExpired(endDate))return;
  for(final value in parsed){
   final parts=value.split(':');
   final hour=int.parse(parts[0]),minute=int.parse(parts[1]);
   final now=tz.TZDateTime.now(tz.local);
   var next=tz.TZDateTime(tz.local,now.year,now.month,now.day,hour,minute);
   if(!next.isAfter(now))next=next.add(const Duration(days:1));
   final key='$id|$value';
   final payload=jsonEncode({'id':id,'medicine':medicine,'dose':dose,'time':value,'endDate':endDate??''});
   try {
    await _plugin.zonedSchedule(
     _stableId(key),'حان موعد جرعتك 💊',dose.trim().isEmpty?medicine:'$medicine — $dose',next,
     _notificationDetails,
     androidScheduleMode:AndroidScheduleMode.exactAllowWhileIdle,
     uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
     matchDateTimeComponents:DateTimeComponents.time,
     payload:payload,
    );
   } catch (_) {
    await _plugin.zonedSchedule(
     _stableId(key),'حان موعد جرعتك 💊',dose.trim().isEmpty?medicine:'$medicine — $dose',next,
     _notificationDetails,
     androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
     uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
     matchDateTimeComponents:DateTimeComponents.time,
     payload:payload,
    );
   }
  }
 }
 static const NotificationDetails _notificationDetails=NotificationDetails(
  android:AndroidNotificationDetails(
   'sehati_medication_reminders','تذكير الأدوية',
   channelDescription:'تذكيرات مواعيد تناول الأدوية',
   importance:Importance.max,priority:Priority.high,
   category:AndroidNotificationCategory.reminder,
   actions:<AndroidNotificationAction>[
    AndroidNotificationAction('taken','تم تناولها',showsUserInterface:false,cancelNotification:true),
    AndroidNotificationAction('snooze','غفوة 10 دقائق',showsUserInterface:false,cancelNotification:true),
   ],
  ),
  iOS:DarwinNotificationDetails(
   presentAlert:true,presentBadge:true,presentSound:true,
   categoryIdentifier:'medication_reminder',
  ),
 );

 static Future<List<Map<String,dynamic>>> getDoseLog() async {
  final raw=await _storage.read(key:_doseLogKey);
  if(raw==null||raw.isEmpty)return <Map<String,dynamic>>[];
  try{final decoded=jsonDecode(raw);return decoded is List?decoded.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}catch(_){return <Map<String,dynamic>>[];}
 }
 static Future<void> _recordDose(Map<String,dynamic> data,String action) async {
  final logs=await getDoseLog();
  logs.insert(0,{'action':action,'medicine':data['medicine']??'','dose':data['dose']??'','time':data['time']??'','at':DateTime.now().toIso8601String()});
  if(logs.length>100)logs.removeRange(100,logs.length);
  await _storage.write(key:_doseLogKey,value:jsonEncode(logs));
 }
 static Future<void> handleNotificationResponse(NotificationResponse response) async {
  final action=response.actionId ?? '';
  if(action!='taken'&&action!='snooze')return;
  final raw=response.payload;
  if(raw==null||raw.isEmpty)return;
  Map<String,dynamic> data;
  try{data=Map<String,dynamic>.from(jsonDecode(raw) as Map);}catch(_){return;}
  if(isExpired(data['endDate']?.toString())){
   await cancel(data['id']?.toString()??'');
   return;
  }
  await _recordDose(data,action);
  if(action=='snooze'){
   await initialize();
   final id='${data['id']}|snooze|${DateTime.now().microsecondsSinceEpoch}';
   final when=tz.TZDateTime.now(tz.local).add(const Duration(minutes:10));
   await _plugin.zonedSchedule(
    _stableId(id),'تذكير مؤجل 💊','${data['medicine']??'الدواء'} — ${data['dose']??''}',
    when,_notificationDetails,
    androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,
    uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,
    payload:raw,
   );
  }
 }
 static Future<void> cancel(String id)async{
  await initialize();
  final plans=await getPlans();
  Map<String,dynamic>? plan;
  for(final item in plans){if(item['id'].toString()==id){plan=item;break;}}
  final values=parseTimes(plan?['times']??plan?['time']);
  if(values.isEmpty){await _plugin.cancel(_stableId(id));return;}
  for(final time in values){await _plugin.cancel(_stableId('$id|$time'));}
 }
}
