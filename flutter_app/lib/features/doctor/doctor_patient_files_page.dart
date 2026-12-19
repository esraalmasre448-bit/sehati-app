import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';

class DoctorPatientFilesPage extends StatefulWidget {
 const DoctorPatientFilesPage({super.key,required this.patientId,required this.patientName});
 final String patientId,patientName;
 @override State<DoctorPatientFilesPage> createState()=>_DoctorPatientFilesPageState();
}
class _DoctorPatientFilesPageState extends State<DoctorPatientFilesPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctor/patients/${widget.patientId}/medical-files');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 Future<void> openHealthProfile()async{
  try{
   final r=await api.get('/api/v1/doctor/patients/${widget.patientId}/health-profile');
   final p=r['profile'] as Map<String,dynamic>?;
   if(!mounted)return;
   if(p==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('لم ينشئ المريض ملفاً صحياً بعد.')));return;}
   showDialog<void>(context:context,builder:(ctx)=>AlertDialog(
    title:const Text('الملف الصحي بموافقة المريض'),
    content:SizedBox(width:360,child:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
     for(final entry in <String,String>{'فصيلة الدم':'bloodType','الحساسيات':'allergies','الحالات المزمنة':'conditions','التاريخ الطبي':'medicalHistory','العمليات السابقة':'surgeries','جهة اتصال الطوارئ':'emergencyContact','ملاحظات':'notes'}.entries)
      Padding(padding:const EdgeInsets.only(bottom:10),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
       Text(entry.key,style:const TextStyle(fontWeight:FontWeight.bold)),
       Text((p[entry.value]??'غير مضاف').toString()),
      ])),
    ]))),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إغلاق'))],
   ));
  }on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('لا يمكن عرض الملف دون موافقة المريض.')));}
 }
 Future<void> open(String id)async{try{final r=await api.get('/api/v1/doctor/medical-files/$id/download');final ok=await launchUrl(Uri.parse(r['url'].toString()),mode:LaunchMode.externalApplication);if(!ok&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('ملفات • ${widget.patientName}'),actions:[IconButton(tooltip:'الملف الصحي بموافقة المريض',onPressed:openHealthProfile,icon:const Icon(Icons.health_and_safety_outlined))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الملفات الطبية.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('لا توجد ملفات طبية محفوظة.'));return ListView(children:s.data!.map((f)=>ListTile(leading:const Icon(Icons.description_outlined),title:Text((f['fileName']??'ملف طبي').toString()),subtitle:Text('${f['category']??''}${(f['familyMemberName']??'').toString().isNotEmpty?' • ${f['familyMemberName']}':''}'),onTap:()=>open(f['id'].toString()),trailing:const Icon(Icons.open_in_new))).toList());}));
}
