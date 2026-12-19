import 'package:flutter/material.dart';
import '../../core/audio/booking_sound_cues.dart';
import '../../core/api/api_client.dart';

class AppointmentBookingPage extends StatefulWidget {
  const AppointmentBookingPage({super.key, required this.doctor});
  final Map<String, dynamic> doctor;
  @override State<AppointmentBookingPage> createState()=>_AppointmentBookingPageState();
}
class _AppointmentBookingPageState extends State<AppointmentBookingPage>{
  final ApiClient api=ApiClient();
  DateTime selected=DateTime.now();
  final note=TextEditingController();
  bool busy=false;
  String result='';
  String visitType='CONSULTATION';
  List<Map<String,dynamic>> familyMembers=[];
  String? selectedFamilyMemberId;
  @override void initState(){super.initState();_loadFamilyMembers();}
  Future<void> _loadFamilyMembers() async {try{final r=await api.get('/api/v1/family-members');final rows=r['items'];if(mounted)setState(()=>familyMembers=rows is List?rows.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():[]);}catch(_){}}
  @override void dispose(){note.dispose();api.close();super.dispose();}
  Future<void> book() async{
    final doctorId=(widget.doctor['uid']??widget.doctor['id']??'').toString();
    if(doctorId.isEmpty){setState(()=>result='معرّف الطبيب غير صالح.');return;}
    setState((){busy=true;result='';});
    try{
      final date='${selected.year.toString().padLeft(4,'0')}-${selected.month.toString().padLeft(2,'0')}-${selected.day.toString().padLeft(2,'0')}';
      final body=<String,dynamic>{'doctorId':doctorId,'date':date,'visitType':visitType,'note':note.text.trim()};
      if(selectedFamilyMemberId!=null)body['familyMemberId']=selectedFamilyMemberId;
      final data=await api.post('/api/v1/appointments',body:body);
      final status=(data['status']??'').toString();
      final messages={'OK':'تم إرسال طلب الحجز. رقم دورك: ${data['number']??'-'}، الساعة: ${data['time']??'-'}','EXIST':'لديك حجز مؤكد مسبقاً. رقم الدور: ${data['number']??'-'}','PENDING_EXIST':'لديك طلب حجز قيد المراجعة. رقم الدور: ${data['number']??'-'}','DAY_OFF':'الطبيب لا يستقبل في هذا اليوم.','CAPACITY':'اكتمل عدد المراجعين لهذا اليوم.','FULL':'لا توجد مواعيد متاحة في هذا اليوم.','DOCTOR_UNAVAILABLE':'الطبيب غير متاح للحجز حالياً.'};
      if(status=='OK')BookingSoundCues.play('booking_created');
      if(mounted)setState(()=>result=messages[status]??'تم استلام الرد: $status');
    }on ApiException catch(e){if(mounted)setState(()=>result=e.message);}
    catch(_){if(mounted)setState(()=>result='تعذر الاتصال بخادم صحتي.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){final doctorAvailable=widget.doctor['available']!=false;return Scaffold(appBar:AppBar(title:const Text('حجز موعد')),body:ListView(padding:const EdgeInsets.all(18),children:[
    Text((widget.doctor['name']??'الطبيب').toString(),style:Theme.of(context).textTheme.titleLarge),
    Text('${widget.doctor['specialty']??''} • ${widget.doctor['city']??''}'),
    const SizedBox(height:18),const Text('اختر تاريخ الزيارة'),const SizedBox(height:8),
    OutlinedButton.icon(onPressed:busy?null:()async{final today=DateTime.now();final picked=await showDatePicker(context:context,initialDate:selected.isBefore(DateTime(today.year,today.month,today.day))?today:selected,firstDate:DateTime(today.year,today.month,today.day),lastDate:DateTime(today.year+1,today.month,today.day),locale:const Locale('ar'));if(picked!=null)setState(()=>selected=picked);},icon:const Icon(Icons.calendar_month),label:Text('${selected.day}/${selected.month}/${selected.year}')),
    const SizedBox(height:12),DropdownButtonFormField<String>(value:selectedFamilyMemberId??'',decoration:const InputDecoration(labelText:'الموعد لمين؟'),items:[const DropdownMenuItem(value:'',child:Text('لي أنا')),...familyMembers.map((m)=>DropdownMenuItem(value:m['id'].toString(),child:Text((m['fullName']??m['name']??'فرد العائلة').toString())))],onChanged:busy?null:(v)=>setState(()=>selectedFamilyMemberId=v==null||v.isEmpty?null:v)),
    const SizedBox(height:12),DropdownButtonFormField<String>(value:visitType,decoration:const InputDecoration(labelText:'نوع الزيارة'),items:const[DropdownMenuItem(value:'CONSULTATION',child:Text('استشارة')),DropdownMenuItem(value:'FOLLOW_UP',child:Text('متابعة'))],onChanged:busy?null:(v)=>setState(()=>visitType=v??'CONSULTATION')),
    const SizedBox(height:12),TextField(controller:note,maxLines:3,maxLength:300,decoration:const InputDecoration(labelText:'ملاحظة للطبيب (اختياري)')),
    const SizedBox(height:12),if(!doctorAvailable)const Padding(padding:EdgeInsets.only(bottom:10),child:Text('الطبيب غير متاح لاستقبال الحجوزات حالياً.')),
    FilledButton.icon(onPressed:busy||!doctorAvailable?null:book,icon:const Icon(Icons.event_available),label:Text(busy?'جارٍ إرسال الطلب...':'إرسال طلب الحجز')),
    if(result.isNotEmpty)Padding(padding:const EdgeInsets.only(top:16),child:Text(result,style:const TextStyle(fontWeight:FontWeight.w600))),
    const SizedBox(height:10),const Text('إرسال الطلب لا يعني تأكيد الموعد؛ ينتظر موافقة الطبيب.',style:TextStyle(color:Colors.blueGrey,fontSize:12)),
  ]));}
}
