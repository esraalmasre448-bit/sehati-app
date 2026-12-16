import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class MedicationReminderService {
 MedicationReminderService._();
 static final FlutterLocalNotificationsPlugin _plugin=FlutterLocalNotificationsPlugin();
 static Future<void>? _initializing;
 static Future<void> initialize() {
  _initializing??=_initialize();
  return _initializing!;
 }
 static Future<void> _initialize()async{
  tzdata.initializeTimeZones();
  final zone=await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(zone));
  const android=AndroidInitializationSettings('@mipmap/ic_launcher');
  const darwin=DarwinInitializationSettings(requestAlertPermission:true,requestBadgePermission:true,requestSoundPermission:true);
  await _plugin.initialize(const InitializationSettings(android:android,iOS:darwin));
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestExactAlarmsPermission();
 }
 static const String _plansKey='sehati_local_medication_plans';
 static Future<List<Map<String,dynamic>>> getPlans() async {
  final prefs=await SharedPreferences.getInstance();
  final raw=prefs.getString(_plansKey);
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
  final prefs=await SharedPreferences.getInstance();
  await prefs.setString(_plansKey,jsonEncode(plans));
 }
 static Future<void> removePlan(String id) async {
  final plans=await getPlans();
  plans.removeWhere((item)=>item['id'].toString()==id);
  final prefs=await SharedPreferences.getInstance();
  await prefs.setString(_plansKey,jsonEncode(plans));
 }
 static int _stableId(String value){var hash=2166136261;for(final unit in value.codeUnits){hash^=unit;hash=(hash*16777619)&0x7fffffff;}return hash;}
 static Future<void> schedule({required String id,required String medicine,required String time})async{
  await initialize();
  final parts=time.split(':');if(parts.length<2)throw const FormatException('Expected HH:mm');
  final hour=int.tryParse(parts[0]),minute=int.tryParse(parts[1]);
  if(hour==null||minute==null||hour<0||hour>23||minute<0||minute>59)throw const FormatException('Invalid reminder time');
  final now=tz.TZDateTime.now(tz.local);
  var next=tz.TZDateTime(tz.local,now.year,now.month,now.day,hour,minute);
  if(!next.isAfter(now))next=next.add(const Duration(days:1));
  const details=NotificationDetails(
   android:AndroidNotificationDetails('sehati_medication_reminders','تذكير الأدوية',channelDescription:'تذكيرات مواعيد تناول الأدوية',importance:Importance.max,priority:Priority.high,category:AndroidNotificationCategory.reminder),
   iOS:DarwinNotificationDetails(presentAlert:true,presentBadge:true,presentSound:true),
  );
  try {
   await _plugin.zonedSchedule(_stableId(id),'موعد الدواء','حان وقت تناول: $medicine',next,details,androidScheduleMode:AndroidScheduleMode.exactAllowWhileIdle,uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,matchDateTimeComponents:DateTimeComponents.time);
  } catch (_) {
   await _plugin.zonedSchedule(_stableId(id),'موعد الدواء','حان وقت تناول: $medicine',next,details,androidScheduleMode:AndroidScheduleMode.inexactAllowWhileIdle,uiLocalNotificationDateInterpretation:UILocalNotificationDateInterpretation.absoluteTime,matchDateTimeComponents:DateTimeComponents.time);
  }
 }
 static Future<void> cancel(String id)async{await initialize();await _plugin.cancel(_stableId(id));}
}
