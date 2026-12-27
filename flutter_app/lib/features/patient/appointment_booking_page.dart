import 'package:flutter/material.dart';
import '../../core/audio/booking_sound_cues.dart';
import '../../core/api/api_client.dart';
import '../doctor/doctor_workdays.dart';
import 'doctor_avatar.dart';

class AppointmentBookingPage extends StatefulWidget {
  const AppointmentBookingPage({super.key, required this.doctor, this.apiClient});
  final Map<String, dynamic> doctor;
  final ApiClient? apiClient;
  @override State<AppointmentBookingPage> createState()=>_AppointmentBookingPageState();
}
class _AppointmentBookingPageState extends State<AppointmentBookingPage>{
  late final ApiClient api;
  List<DateTime> availableDays=[];
  DateTime selected=DateTime.now();
  List<Map<String,dynamic>> branches=[];
  String? selectedBranchId;
  final note=TextEditingController();
  bool busy=false;
  String result='';
  String visitType='CONSULTATION';
  List<Map<String,dynamic>> familyMembers=[];
  String? selectedFamilyMemberId;
  @override void initState(){super.initState();api=widget.apiClient??ApiClient();availableDays=nextDoctorWorkDays(widget.doctor['workDays']);if(availableDays.isNotEmpty)selected=availableDays.first;_loadFamilyMembers();_loadBranches();}
  Future<void> _loadBranches()async{
    try{
      final r=await api.get('/api/v1/doctors/${(widget.doctor['uid']??widget.doctor['id']??'').toString()}/branches');
      final raw=r['items'];
      final loaded=raw is List?raw.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];
      if(!mounted)return;
      setState((){branches=loaded;selectedBranchId=loaded.isEmpty?null:loaded.first['id']?.toString();_rebuildAvailableDays();});
    }catch(_){if(mounted)setState(()=>result='تعذر تحميل فروع العيادة.');}
  }
  void _rebuildAvailableDays(){
    Map<String,dynamic>? branch;for(final item in branches){if(item['id']?.toString()==selectedBranchId){branch=item;break;}}
    final raw=branch?['workingHours'];
    final schedule=raw is Map?Map<String,dynamic>.from(raw):<String,dynamic>{};
    final hasBranchSchedule=schedule.isNotEmpty;
    if(!hasBranchSchedule){availableDays=nextDoctorWorkDays(widget.doctor['workDays']);}
    else{
      availableDays=[];
      final today=DateTime.now();
      for(var i=0;i<30&&availableDays.length<7;i++){
        final day=DateTime(today.year,today.month,today.day).add(Duration(days:i));
        final entry=schedule['${day.weekday}'];
        if(entry is Map&&entry['enabled']==true)availableDays.add(day);
      }
    }
    if(availableDays.isNotEmpty&&!availableDays.any((d)=>d.year==selected.year&&d.month==selected.month&&d.day==selected.day))selected=availableDays.first;
  }
  Future<void> _loadFamilyMembers() async {try{final r=await api.get('/api/v1/family-members');final rows=r['items'];if(mounted)setState(()=>familyMembers=rows is List?rows.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[]);}catch(_){}}
  @override void dispose(){note.dispose();if(widget.apiClient==null)api.close();super.dispose();}
  Future<void> book() async{
    final doctorId=(widget.doctor['uid']??widget.doctor['id']??'').toString();
    if(doctorId.isEmpty){setState(()=>result='معرّف الطبيب غير صالح.');return;}
    if(branches.isNotEmpty&&selectedBranchId==null){setState(()=>result='لا يوجد فرع متاح للحجز حالياً.');return;}
    if(availableDays.isEmpty){setState(()=>result='لا توجد أيام استقبال متاحة لهذا الفرع خلال الفترة القادمة.');return;}
    setState((){busy=true;result='';});
    try{
      final date='${selected.year.toString().padLeft(4,'0')}-${selected.month.toString().padLeft(2,'0')}-${selected.day.toString().padLeft(2,'0')}';
      final body=<String,dynamic>{'doctorId':doctorId,'date':date,'visitType':visitType,'note':note.text.trim()};
      if(selectedBranchId!=null)body['branchId']=selectedBranchId;
      if(selectedFamilyMemberId!=null)body['familyMemberId']=selectedFamilyMemberId;
      final data=await api.post('/api/v1/appointments',body:body);
      final status=(data['status']??'').toString();
      final messages={'OK':'تم إرسال طلب الحجز. رقم دورك: ${data['number']??'-'}، الساعة: ${data['time']??'-'}','EXIST':'لديك حجز مؤكد مسبقاً. رقم الدور: ${data['number']??'-'}','PENDING_EXIST':'لديك طلب حجز قيد المراجعة. رقم الدور: ${data['number']??'-'}','DAY_OFF':'الطبيب لا يستقبل في هذا اليوم.','CAPACITY':'اكتمل عدد المراجعين لهذا اليوم.','FULL':'لا توجد مواعيد متاحة في هذا اليوم.','DOCTOR_UNAVAILABLE':'الطبيب غير متاح للحجز حالياً.','BRANCH_REQUIRED':'اختر فرع العيادة لإكمال الحجز.','BRANCH_UNAVAILABLE':'فرع العيادة غير متاح للحجز.','NO_ACTIVE_BRANCHES':'لا يوجد فرع متاح للحجز حالياً.','BRANCH_DAY_OFF':'الفرع لا يستقبل الحجوزات في هذا اليوم.'};
      if(status=='OK')BookingSoundCues.play('booking_created');
      if(mounted)setState(()=>result=messages[status]??'تم استلام الرد: $status');
    }on ApiException catch(e){if(mounted)setState(()=>result=e.message);}
    catch(_){if(mounted)setState(()=>result='تعذر الاتصال بخادم صحتي.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  bool _isToday(DateTime day){final today=DateTime.now();return day.year==today.year&&day.month==today.month&&day.day==today.day;}
  @override Widget build(BuildContext context){final doctorAvailable=widget.doctor['available']!=false;return Scaffold(appBar:AppBar(title:const Text('حجز موعد')),body:ListView(padding:const EdgeInsets.all(18),children:[
    Row(children:[
      DoctorAvatar(photo:widget.doctor['photo']?.toString(),name:(widget.doctor['name']??'الطبيب').toString(),radius:32),
      const SizedBox(width:12),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text((widget.doctor['name']??'الطبيب').toString(),style:Theme.of(context).textTheme.titleLarge),
        Text('${widget.doctor['specialty']??''} • ${widget.doctor['city']??''}'),
      ])),
    ]),
    if(branches.isNotEmpty)...[
      const SizedBox(height:14),
      DropdownButtonFormField<String>(value:selectedBranchId,decoration:const InputDecoration(labelText:'اختر فرع العيادة'),items:branches.map((b)=>DropdownMenuItem(value:b['id'].toString(),child:Text('${b['name']??b['city']??'فرع'} • ${b['city']??''}'))).toList(),onChanged:busy?null:(v){if(v!=null)setState((){selectedBranchId=v;_rebuildAvailableDays();});}),
    ],
    const SizedBox(height:18),const Text('اختر يوم الزيارة'),const SizedBox(height:8),
    if(branches.isEmpty&&hasRestrictedDoctorWorkDays(widget.doctor['workDays']))
      Padding(padding:const EdgeInsets.only(bottom:6),child:Text('أيام دوام الطبيب: ${doctorWorkDaysLabel(normalizeDoctorWorkDays(widget.doctor['workDays']))}',style:TextStyle(color:Theme.of(context).colorScheme.secondary,fontSize:13))),
    if(availableDays.isEmpty)const Text('لا توجد أيام استقبال متاحة لهذا الفرع حالياً.'),
    if(availableDays.isNotEmpty)SingleChildScrollView(
      scrollDirection:Axis.horizontal,
      child:Row(children:[
        for(final day in availableDays)
          Padding(
            padding:const EdgeInsetsDirectional.only(end:8),
            child:FilterChip(
              selected:day.year==selected.year&&day.month==selected.month&&day.day==selected.day,
              onSelected:busy?null:(_)=>setState(()=>selected=day),
              label:Text(_isToday(day)?'اليوم':'${doctorWorkDayNames[calendarWeekDay(day)]} ${day.day}/${day.month}'),
            ),
          ),
      ]),
    ),
    const SizedBox(height:12),DropdownButtonFormField<String>(value:selectedFamilyMemberId??'',decoration:const InputDecoration(labelText:'الموعد لمين؟'),items:[const DropdownMenuItem(value:'',child:Text('لي أنا')),...familyMembers.map((m)=>DropdownMenuItem(value:m['id'].toString(),child:Text((m['fullName']??m['name']??'فرد العائلة').toString())))],onChanged:busy?null:(v)=>setState(()=>selectedFamilyMemberId=v==null||v.isEmpty?null:v)),
    const SizedBox(height:12),DropdownButtonFormField<String>(value:visitType,decoration:const InputDecoration(labelText:'نوع الزيارة'),items:const[DropdownMenuItem(value:'CONSULTATION',child:Text('استشارة')),DropdownMenuItem(value:'FOLLOW_UP',child:Text('متابعة'))],onChanged:busy?null:(v)=>setState(()=>visitType=v??'CONSULTATION')),
    const SizedBox(height:12),TextField(controller:note,maxLines:3,maxLength:300,decoration:const InputDecoration(labelText:'ملاحظة للطبيب (اختياري)')),
    const SizedBox(height:12),if(!doctorAvailable)const Padding(padding:EdgeInsets.only(bottom:10),child:Text('الطبيب غير متاح لاستقبال الحجوزات حالياً.')),
    FilledButton.icon(onPressed:busy||!doctorAvailable||availableDays.isEmpty?null:book,icon:const Icon(Icons.event_available),label:Text(busy?'جارٍ إرسال الطلب...':'إرسال طلب الحجز')),
    if(result.isNotEmpty)Padding(padding:const EdgeInsets.only(top:16),child:Text(result,style:const TextStyle(fontWeight:FontWeight.w600))),
    const SizedBox(height:10),const Text('إرسال الطلب لا يعني تأكيد الموعد؛ ينتظر موافقة الطبيب.',style:TextStyle(color:Colors.blueGrey,fontSize:12)),
  ]));}
}
