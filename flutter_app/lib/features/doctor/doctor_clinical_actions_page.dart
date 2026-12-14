import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorClinicalActionsPage extends StatefulWidget {
 const DoctorClinicalActionsPage({super.key,required this.appointment});
 final Map<String,dynamic> appointment;
 @override State<DoctorClinicalActionsPage> createState()=>_DoctorClinicalActionsPageState();
}
class _DoctorClinicalActionsPageState extends State<DoctorClinicalActionsPage> with SingleTickerProviderStateMixin{
 final api=ApiClient();late final TabController tabs=TabController(length:2,vsync:this);
 final diagnosis=TextEditingController(),instructions=TextEditingController(),medicine=TextEditingController(),dose=TextEditingController(),frequency=TextEditingController(),duration=TextEditingController(),summary=TextEditingController(),recommendations=TextEditingController();
 bool busy=false;String message='';
 @override void dispose(){tabs.dispose();for(final c in [diagnosis,instructions,medicine,dose,frequency,duration,summary,recommendations]){c.dispose();}api.close();super.dispose();}
 Future<void> prescription()async{
  if(diagnosis.text.trim().isEmpty||medicine.text.trim().isEmpty){setState(()=>message='التشخيص واسم دواء واحد على الأقل مطلوبان.');return;}
  setState(()=>busy=true);try{await api.post('/api/v1/doctor/prescriptions',body:{'patientId':widget.appointment['patientId'],'diagnosis':diagnosis.text.trim(),'instructions':instructions.text.trim(),'items':[{'medicine':medicine.text.trim(),'dose':dose.text.trim(),'frequency':frequency.text.trim(),'duration':duration.text.trim()}]});if(mounted)setState(()=>message='تم إنشاء الوصفة وإضافتها إلى ملف المريض.');}
  on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر إنشاء الوصفة.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> saveSummary()async{
  if(summary.text.trim().isEmpty&&diagnosis.text.trim().isEmpty&&recommendations.text.trim().isEmpty){setState(()=>message='أدخل ملخصاً أو تشخيصاً أو توصيات.');return;}
  setState(()=>busy=true);try{await api.post('/api/v1/doctor/appointments/${widget.appointment['id']}/summary',body:{'summary':summary.text.trim(),'diagnosis':diagnosis.text.trim(),'recommendations':recommendations.text.trim()});if(mounted)setState(()=>message='تم حفظ ملخص الزيارة.');}
  on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حفظ الملخص.');}finally{if(mounted)setState(()=>busy=false);}
 }
 Widget field(TextEditingController c,String label,{int lines=1})=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,maxLines:lines,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('التوثيق الطبي'),bottom:TabBar(controller:tabs,tabs:const[Tab(text:'وصفة طبية'),Tab(text:'ملخص الزيارة')])),body:ListView(children:[
  Padding(padding:const EdgeInsets.fromLTRB(16,12,16,0),child:Text('المريض: ${widget.appointment['patientName']??''}')),
  SizedBox(height:MediaQuery.of(context).size.height*.72,child:TabBarView(controller:tabs,children:[
   ListView(padding:const EdgeInsets.all(16),children:[field(diagnosis,'التشخيص',lines:2),field(instructions,'تعليمات عامة',lines:2),field(medicine,'اسم الدواء'),field(dose,'الجرعة'),field(frequency,'عدد مرات الاستخدام'),field(duration,'المدة'),FilledButton(onPressed:busy?null:prescription,child:const Text('حفظ الوصفة'))]),
   ListView(padding:const EdgeInsets.all(16),children:[field(diagnosis,'التشخيص',lines:2),field(summary,'ملخص الزيارة',lines:5),field(recommendations,'التوصيات',lines:4),FilledButton(onPressed:busy?null:saveSummary,child:const Text('حفظ الملخص'))])
  ])),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(16),child:Text(message))
 ]));
}
