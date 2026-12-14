import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class FamilyHealthProfilePage extends StatefulWidget {
 const FamilyHealthProfilePage({super.key,required this.familyMemberId,required this.name});
 final String familyMemberId,name;
 @override State<FamilyHealthProfilePage> createState()=>_FamilyHealthProfilePageState();
}
class _FamilyHealthProfilePageState extends State<FamilyHealthProfilePage>{
 final api=ApiClient();final blood=TextEditingController(),allergies=TextEditingController(),conditions=TextEditingController(),history=TextEditingController(),surgeries=TextEditingController(),emergency=TextEditingController(),notes=TextEditingController();
 bool loading=true,saving=false;String message='';
 @override void initState(){super.initState();_load();}
 @override void dispose(){for(final c in [blood,allergies,conditions,history,surgeries,emergency,notes]){c.dispose();}api.close();super.dispose();}
 Future<void> _load()async{try{final r=await api.get('/api/v1/family-members/${widget.familyMemberId}/health-profile');final p=r['profile'] as Map<String,dynamic>?;if(p!=null){blood.text=(p['bloodType']??'').toString();allergies.text=(p['allergies']??'').toString();conditions.text=(p['conditions']??'').toString();history.text=(p['medicalHistory']??'').toString();surgeries.text=(p['surgeries']??'').toString();emergency.text=(p['emergencyContact']??'').toString();notes.text=(p['notes']??'').toString();}}on ApiException catch(e){message=e.message;}catch(_){message='تعذر تحميل الملف الصحي.';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void> _save()async{setState(()=>saving=true);try{await api.put('/api/v1/family-members/${widget.familyMemberId}/health-profile',body:{'bloodType':blood.text.trim(),'allergies':allergies.text.trim(),'conditions':conditions.text.trim(),'medicalHistory':history.text.trim(),'surgeries':surgeries.text.trim(),'emergencyContact':emergency.text.trim(),'notes':notes.text.trim()});if(mounted)setState(()=>message='تم حفظ الملف الصحي.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حفظ الملف.');}finally{if(mounted)setState(()=>saving=false);}}
 Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,maxLines:label=='فصيلة الدم'||label=='جهة اتصال للطوارئ'?1:3,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context){if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));return Scaffold(appBar:AppBar(title:Text('الملف الصحي • ${widget.name}')),body:ListView(padding:const EdgeInsets.all(16),children:[
  const Text('احفظ المعلومات الصحية لهذا الفرد ضمن حسابك، وشاركها مع الطبيب عند الحاجة.'),const SizedBox(height:12),
  field(blood,'فصيلة الدم'),field(allergies,'الحساسيات'),field(conditions,'الأمراض المزمنة'),field(history,'التاريخ الطبي'),field(surgeries,'العمليات السابقة'),field(emergency,'جهة اتصال للطوارئ'),field(notes,'ملاحظات'),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(message)),
  FilledButton(onPressed:saving?null:_save,child:Text(saving?'جارٍ الحفظ...':'حفظ الملف الصحي'))
 ]));}
}
