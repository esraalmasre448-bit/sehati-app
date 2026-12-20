import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import 'doctor_patient_files_page.dart';
class DoctorPatientsPage extends StatefulWidget {
 const DoctorPatientsPage({super.key});
 @override State<DoctorPatientsPage> createState()=>_DoctorPatientsPageState();
}
class _DoctorPatientsPageState extends State<DoctorPatientsPage> {
 final api=ApiClient(); final search=TextEditingController(); late Future<List<Map<String,dynamic>>> future; int tab=0;
 @override void initState(){super.initState();future=_load();search.addListener(()=>setState((){}));}
 @override void dispose(){search.dispose();api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load() async {final r=await api.get('/api/v1/doctor/patients');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 void reload()=>setState(()=>future=_load());
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('قائمة المرضى'),actions:[IconButton(onPressed:reload,tooltip:'تحديث',icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('تعذر تحميل قائمة المرضى.'),TextButton(onPressed:reload,child:const Text('إعادة المحاولة'))]));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  final q=search.text.trim().toLowerCase();
  final rows=s.data!.where((p){final n=(p['appointmentCount'] as num?)?.toInt()??0;final t=tab==0||(tab==1&&n==1)||(tab==2&&n>1);final text='${p['name']??''} ${p['phone']??''}'.toLowerCase();return t&&(q.isEmpty||text.contains(q));}).toList();
  return Column(children:[
   Padding(padding:const EdgeInsets.all(12),child:TextField(controller:search,decoration:const InputDecoration(prefixIcon:Icon(Icons.search),labelText:'ابحث بالاسم أو الهاتف'))),
   Wrap(spacing:8,children:[for(var i=0;i<3;i++)ChoiceChip(label:Text(['الكل','جدد','متابَعون'][i]),selected:tab==i,onSelected:(_)=>setState(()=>tab=i))]),
   Expanded(child:rows.isEmpty?const Center(child:Text('لا يوجد مرضى مطابقون.')):ListView.builder(itemCount:rows.length,itemBuilder:(context,i){
    final p=rows[i],id=(p['patientId']??'').toString(),name=(p['name']??'مريض').toString(),count=(p['appointmentCount'] as num?)?.toInt()??0;
    return Card(child:ListTile(leading:CircleAvatar(child:Text(name.isEmpty?'؟':name.substring(0,1))),title:Text(name),subtitle:Text('${p['phone']??''}\nالحجوزات: $count • آخر موعد: ${p['lastAppointment']??''}'),isThreeLine:true,trailing:const Icon(Icons.folder_open),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorPatientFilesPage(patientId:id,patientName:name)))));
   }))
  ]);
 }));
}
