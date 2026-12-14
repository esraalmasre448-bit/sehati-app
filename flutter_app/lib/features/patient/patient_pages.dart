import 'package:flutter/material.dart';
import '../../data/sehati_data.dart';
import 'appointment_booking_page.dart';
import 'communication_pages.dart';
import '../../core/api/api_client.dart';

class DoctorsPage extends StatefulWidget {
 const DoctorsPage({super.key});
 @override State<DoctorsPage> createState()=>_DoctorsPageState();
}
class _DoctorsPageState extends State<DoctorsPage> {
 final search=TextEditingController(); String specialty='';
 static const specs=['طب عام','طب الأطفال','النسائية والتوليد','القلبية','الجلدية','العظمية','العيون','الأنف والأذن والحنجرة','الأعصاب','الهضمية','الأسنان','الجراحة'];
 @override void dispose(){search.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('الأطباء والتخصصات')),
  body:Column(children:[
   Padding(padding:const EdgeInsets.all(12),child:TextField(controller:search,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث بالاسم أو المدينة أو التخصص'))),
   SizedBox(height:48,child:ListView(scrollDirection:Axis.horizontal,children:[
    ChoiceChip(label:const Text('الكل'),selected:specialty.isEmpty,onSelected:(_)=>setState(()=>specialty='')),
    ...specs.map((s)=>Padding(padding:const EdgeInsets.symmetric(horizontal:3),child:ChoiceChip(label:Text(s),selected:specialty==s,onSelected:(_)=>setState(()=>specialty=s))))
   ])),
   Expanded(child:StreamBuilder(stream:SehatiData.doctors(query:search.text,specialty:specialty),builder:(context,s){
    if(s.hasError)return const Center(child:Text('تعذر تحميل الدليل.'));
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    if(s.data!.isEmpty)return const Center(child:Text('لا توجد نتائج.'));
    return ListView(children:s.data!.map((d)=>Card(child:ListTile(
     leading:const CircleAvatar(child:Icon(Icons.medical_services)),
     title:Text(d['name']??'طبيب'),
     subtitle:Text('${d['specialty']??''} • ${d['city']??''}'),
     onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorDetailPage(doctor:d))),
    ))).toList());
   }))
  ])
 );
}
class DoctorDetailPage extends StatefulWidget {
 const DoctorDetailPage({super.key,required this.doctor});final Map<String,dynamic> doctor;
 @override State<DoctorDetailPage> createState()=>_DoctorDetailPageState();
}
class _DoctorDetailPageState extends State<DoctorDetailPage>{
 bool favorite=false,busy=false;
 @override void initState(){super.initState();_loadFavorite();}
 Future<void> _loadFavorite()async{try{final list=await SehatiData.favorites();if(mounted)setState(()=>favorite=list.any((d)=>(d['doctorId']??'').toString()==(widget.doctor['uid']??'').toString()));}catch(_){}}
 Future<void> _toggleFavorite()async{if(busy)return;setState(()=>busy=true);try{final id=(widget.doctor['uid']??'').toString();if(favorite){await SehatiData.removeFavorite(id);}else{await SehatiData.addFavorite(id);}if(mounted)setState(()=>favorite=!favorite);}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحديث المفضلة.')));}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> _messageDoctor()async{try{final id=(widget.doctor['uid']??'').toString();final conversation=await SehatiData.createConversation(doctorId:id);final user=await SehatiData.currentUser();if(!mounted)return;await Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationPage(conversationId:conversation['id'].toString(),userId:(user['id']??'').toString(),title:(widget.doctor['name']??'الطبيب').toString())));}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر بدء المحادثة.')));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text((widget.doctor['name']??'ملف الطبيب').toString()),actions:[IconButton(onPressed:busy?null:_toggleFavorite,icon:Icon(favorite?Icons.favorite:Icons.favorite_border),tooltip:'المفضلة')]),body:ListView(padding:const EdgeInsets.all(16),children:[
  ListTile(title:Text((widget.doctor['name']??'').toString()),subtitle:Text('${widget.doctor['specialty']??''} • ${widget.doctor['city']??''}')),
  if(widget.doctor['clinicName']!=null)ListTile(title:const Text('العيادة'),subtitle:Text(widget.doctor['clinicName'].toString())),
  if(widget.doctor['address']!=null)ListTile(title:const Text('العنوان'),subtitle:Text(widget.doctor['address'].toString())),
  const SizedBox(height:16),
  FilledButton.icon(onPressed:_messageDoctor,icon:const Icon(Icons.chat),label:const Text('مراسلة الطبيب')),
  const SizedBox(height:8),
  OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AppointmentBookingPage(doctor:widget.doctor))),icon:const Icon(Icons.calendar_month),label:const Text('احجز موعداً')),
 ]));
}
class PatientHealthPage extends StatefulWidget {
 const PatientHealthPage({super.key});
 @override State<PatientHealthPage> createState()=>_PatientHealthPageState();
}
class _PatientHealthPageState extends State<PatientHealthPage> {
 final fields=List.generate(5,(_)=>TextEditingController()); bool loaded=false,busy=false; String msg='';
 static const labels=['فصيلة الدم','الحساسيات','الأمراض والحالات المزمنة','جهة اتصال للطوارئ','ملاحظات'];
 @override void dispose(){for(final f in fields){f.dispose();}super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملفي الصحي')),body:StreamBuilder<Map<String,dynamic>?>(stream:SehatiData.health(),builder:(context,s){
  if(s.hasData&&!loaded){final d=s.data??{};const keys=['bloodType','allergies','conditions','emergencyContact','notes'];for(var i=0;i<5;i++){fields[i].text=d[keys[i]]??'';}loaded=true;}
  return ListView(padding:const EdgeInsets.all(16),children:[
   const Text('بياناتك الصحية خاصة بك. لا تشاركها إلا مع طبيب موثوق.'),
   for(var i=0;i<5;i++)Padding(padding:const EdgeInsets.only(top:12),child:TextField(controller:fields[i],maxLines:[1,3,3,1,3][i],decoration:InputDecoration(labelText:labels[i],border:const OutlineInputBorder()))),
   Text(msg),
   FilledButton(onPressed:busy?null:()async{
    setState(()=>busy=true);
    try{await SehatiData.saveHealth({'bloodType':fields[0].text.trim(),'allergies':fields[1].text.trim(),'conditions':fields[2].text.trim(),'emergencyContact':fields[3].text.trim(),'notes':fields[4].text.trim()});msg='تم الحفظ.';}
    catch(_){msg='فشل الحفظ؛ تحقق من صلاحيات Firestore.';}
    finally{if(mounted)setState(()=>busy=false);}
   },child:Text(busy?'جارٍ الحفظ':'حفظ الملف الصحي')),
  ]);
 }));
}
class PatientAppointmentsPage extends StatelessWidget {
 const PatientAppointmentsPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('مواعيدي')),body:StreamBuilder<List<Map<String,dynamic>>>(stream:SehatiData.patientAppointments(),builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل المواعيد.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد مواعيد حالياً.'));
  return ListView(children:s.data!.map((a)=>Card(child:ListTile(title:Text('${a['date']??''} • ${a['time']??''}'),subtitle:Text('الحالة: ${a['status']??''}')))).toList());
 }));
}
class PatientPrescriptionsPage extends StatelessWidget {
 const PatientPrescriptionsPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('الوصفات الطبية')),body:StreamBuilder<List<Map<String,dynamic>>>(stream:SehatiData.prescriptions(),builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل الوصفات.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد وصفات محفوظة.'));
  return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((p){
   final items=p['items'] is List?(p['items'] as List):const [];
   return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Icon(Icons.receipt_long),const SizedBox(width:8),Expanded(child:Text((p['diagnosis']??'وصفة طبية').toString(),style:const TextStyle(fontWeight:FontWeight.bold)))]),
    if((p['instructions']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(p['instructions'].toString())),
    for(final item in items.whereType<Map>())Padding(padding:const EdgeInsets.only(top:8),child:Text('• ${item['medicine']??''} — ${item['dose']??''} • ${item['frequency']??''} • ${item['duration']??''}')),
    Padding(padding:const EdgeInsets.only(top:8),child:Text((p['createdAt']??'').toString(),style:Theme.of(context).textTheme.bodySmall)),
   ])));
  }).toList());
 }));
}
