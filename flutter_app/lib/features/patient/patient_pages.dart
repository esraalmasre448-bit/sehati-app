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
   Padding(
    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
    child: Row(children: [
     const Expanded(child: Text('التخصصات الطبية', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
     TextButton(onPressed: () => setState(() => specialty = ''),
       child: const Text('عرض الكل')),
    ]),
   ),
   SizedBox(
    height: 190,
    child: GridView.builder(
     padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
     scrollDirection: Axis.horizontal,
     gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 2, mainAxisSpacing: 9, crossAxisSpacing: 9,
      childAspectRatio: 0.88,
     ),
     itemCount: specs.length,
     itemBuilder: (context, index) {
      final item = specs[index];
      const icons = <String, IconData>{
       'طب عام': Icons.medical_services_rounded,
       'طب الأطفال': Icons.child_care_rounded,
       'النسائية والتوليد': Icons.pregnant_woman_rounded,
       'القلبية': Icons.favorite_rounded,
       'الجلدية': Icons.face_retouching_natural_rounded,
       'العظمية': Icons.accessibility_new_rounded,
       'العيون': Icons.visibility_rounded,
       'الأنف والأذن والحنجرة': Icons.hearing_rounded,
       'الأعصاب': Icons.psychology_rounded,
       'الهضمية': Icons.restaurant_rounded,
       'الأسنان': Icons.mood_rounded,
       'الجراحة': Icons.healing_rounded,
      };
      final selected = specialty == item;
      final accent = index.isEven ? const Color(0xff29cfff) : const Color(0xffb65cff);
      return InkWell(
       borderRadius: BorderRadius.circular(20),
       onTap: () => setState(() => specialty = selected ? '' : item),
       child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
         gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: selected
           ? [const Color(0xff203d82), const Color(0xff40206e)]
           : [const Color(0xff101d3c), const Color(0xff090f25)],
         ),
         borderRadius: BorderRadius.circular(20),
         border: Border.all(color: selected ? accent : const Color(0xff304779), width: selected ? 1.8 : 1),
         boxShadow: [BoxShadow(color: accent.withValues(alpha: selected ? .34 : .13), blurRadius: 12, spreadRadius: 1)],
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
         Icon(icons[item] ?? Icons.local_hospital_rounded, size: 31, color: accent,
          shadows: [Shadow(color: accent.withValues(alpha: .8), blurRadius: 12)]),
         const SizedBox(height: 6),
         Text(item, textAlign: TextAlign.center, maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xfff4f6ff))),
        ]),
       ),
      );
     },
    ),
   ),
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
  const SizedBox(height:8),
  OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorBranchesViewPage(doctorId:(widget.doctor['uid']??'').toString()))),icon:const Icon(Icons.location_city_outlined),label:const Text('فروع العيادة')),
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
    catch(_){msg='فشل الحفظ؛ تحقق من اتصال خادم صحتي.';}
    finally{if(mounted)setState(()=>busy=false);}
   },child:Text(busy?'جارٍ الحفظ':'حفظ الملف الصحي')),
  ]);
 }));
}
class PatientAppointmentsPage extends StatefulWidget {
 const PatientAppointmentsPage({super.key});
 @override State<PatientAppointmentsPage> createState()=>_PatientAppointmentsPageState();
}
class _PatientAppointmentsPageState extends State<PatientAppointmentsPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=SehatiData.patientAppointments().first;}
 void reload()=>setState(()=>future=SehatiData.patientAppointments().first);
 Future<void> showQueue(String id)async{
  try{final q=await SehatiData.queueStatus(id);if(!mounted)return;showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حالة الدور'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('رقم دورك: ${q['queueNumber']??'-'}'),Text('الدور الحالي: ${q['currentNumber']??'-'}'),Text('عدد المرضى قبلك: ${q['peopleAhead']??'-'}'),Text('الوقت المتوقع: ${q['time']??'-'}')]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إغلاق'))]));}
  on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحميل حالة الدور.')));}
 }
 Future<void> cancel(String id)async{
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('إلغاء الموعد؟'),content:const Text('هل تريد إلغاء طلب الموعد؟'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('رجوع')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إلغاء الموعد'))]));
  if(yes!=true)return;
  try{await SehatiData.cancelAppointment(id);if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم إلغاء الموعد.')));reload();}}
  on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر إلغاء الموعد.')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('مواعيدي'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل المواعيد.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد مواعيد حالياً.'));
  return RefreshIndicator(onRefresh:()async=>reload(),child:ListView(children:s.data!.map((a){final status=(a['status']??'').toString(),id=(a['id']??'').toString();return Card(child:ListTile(title:Text('${a['date']??''} • ${a['time']??''}'),subtitle:Text('الحالة: $status'),trailing:status=='pending'||status=='confirmed'?Wrap(children:[IconButton(tooltip:'حالة الدور',icon:const Icon(Icons.queue),onPressed:()=>showQueue(id)),IconButton(tooltip:'إلغاء الموعد',icon:const Icon(Icons.event_busy),onPressed:()=>cancel(id))]):null));}).toList()));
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

class PatientProfilePage extends StatefulWidget {
 const PatientProfilePage({super.key});
 @override State<PatientProfilePage> createState()=>_PatientProfilePageState();
}
class _PatientProfilePageState extends State<PatientProfilePage>{
 final api=ApiClient();final birth=TextEditingController(),city=TextEditingController(),address=TextEditingController(),emergency=TextEditingController();
 String name='',email='',gender='';bool loading=true,saving=false;String message='';
 @override void initState(){super.initState();_load();}
 @override void dispose(){for(final c in [birth,city,address,emergency]){c.dispose();}api.close();super.dispose();}
 Future<void> _load()async{try{final r=await api.get('/api/v1/patients/me/profile');final p=r['profile'] as Map<String,dynamic>?;if(p!=null){name=(p['name']??'').toString();email=(p['email']??'').toString();birth.text=(p['birthDate']??'').toString();city.text=(p['city']??'').toString();address.text=(p['address']??'').toString();emergency.text=(p['emergencyPhone']??'').toString();gender=(p['gender']??'').toString();}}on ApiException catch(e){message=e.message;}catch(_){message='تعذر تحميل الملف الشخصي.';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void> _save()async{setState(()=>saving=true);try{await api.put('/api/v1/patients/me/profile',body:{'birthDate':birth.text.trim().isEmpty?null:birth.text.trim(),'gender':gender.isEmpty?null:gender,'city':city.text.trim(),'address':address.text.trim(),'emergencyPhone':emergency.text.trim()});if(mounted)setState(()=>message='تم حفظ بياناتك الشخصية.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حفظ البيانات.');}finally{if(mounted)setState(()=>saving=false);}}
 Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context){if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));return Scaffold(appBar:AppBar(title:const Text('بياناتي الشخصية')),body:ListView(padding:const EdgeInsets.all(16),children:[
  ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(name),subtitle:Text(email)),
  field(birth,'تاريخ الميلاد (YYYY-MM-DD)'),
  DropdownButtonFormField<String>(initialValue:const ['male','female'].contains(gender)?gender:null,decoration:const InputDecoration(labelText:'الجنس'),items:const[DropdownMenuItem(value:'male',child:Text('ذكر')),DropdownMenuItem(value:'female',child:Text('أنثى'))],onChanged:(v)=>setState(()=>gender=v??'')),
  const SizedBox(height:10),field(city,'المدينة'),field(address,'العنوان'),field(emergency,'رقم للطوارئ'),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(message)),
  FilledButton(onPressed:saving?null:_save,child:Text(saving?'جارٍ الحفظ...':'حفظ البيانات'))
 ]));}
}

class DoctorBranchesViewPage extends StatefulWidget {
 const DoctorBranchesViewPage({super.key,required this.doctorId});final String doctorId;
 @override State<DoctorBranchesViewPage> createState()=>_DoctorBranchesViewPageState();
}
class _DoctorBranchesViewPageState extends State<DoctorBranchesViewPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctors/${widget.doctorId}/branches');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('فروع العيادة')),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الفروع.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('لم يضف الطبيب فروعاً إضافية.'));return ListView(children:s.data!.map((b)=>ListTile(leading:Icon(b['isPrimary']==true?Icons.star:Icons.location_on_outlined),title:Text((b['name']??b['city']??'فرع').toString()),subtitle:Text('${b['city']??''} • ${b['address']??''}'),trailing:b['phone']==null?null:Text(b['phone'].toString()))).toList());}));
}
