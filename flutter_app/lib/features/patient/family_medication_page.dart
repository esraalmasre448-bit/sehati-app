import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import 'family_health_profile_page.dart';
import '../../core/notifications/medication_reminder_service.dart';

/// Family members and medication plans are stored through the Sehati API.
class FamilyAndMedicationPage extends StatefulWidget {
  const FamilyAndMedicationPage({super.key});
  @override State<FamilyAndMedicationPage> createState()=>_FamilyAndMedicationPageState();
}
class _FamilyAndMedicationPageState extends State<FamilyAndMedicationPage> with SingleTickerProviderStateMixin{
  final ApiClient api=ApiClient();
  late final TabController tabs=TabController(length:2,vsync:this);
  final name=TextEditingController(),relation=TextEditingController(),medicine=TextEditingController(),dose=TextEditingController(),time=TextEditingController();
  bool busy=false;String message='';
  List<Map<String,dynamic>> familyMembers=[];String? medicationFamilyId;
  @override void initState(){super.initState();_loadFamily();_syncReminders();}
  Future<void> _loadFamily()async{try{familyMembers=await load('/api/v1/family-members');if(mounted)setState((){});}catch(_){}}
  Future<void> _syncReminders()async{try{final plans=await load('/api/v1/medication-plans');for(final p in plans){if(p['active']==true&&p['archived']!=true){try{await MedicationReminderService.schedule(id:p['id'].toString(),medicine:(p['medicine']??'دواء').toString(),time:(p['time']??'08:00').toString());}catch(_){}}}}catch(_){}}
  Future<List<Map<String,dynamic>>> load(String path)async{final r=await api.get(path);final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
  @override void dispose(){tabs.dispose();name.dispose();relation.dispose();medicine.dispose();dose.dispose();time.dispose();api.close();super.dispose();}
  Future<void> addFamily()async{
    if(name.text.trim().isEmpty||relation.text.trim().isEmpty){setState(()=>message='اكتب الاسم وصلة القرابة.');return;}
    setState((){busy=true;message='';});
    try{await api.post('/api/v1/family-members',body:{'name':name.text.trim(),'relation':relation.text.trim()});name.clear();relation.clear();setState(()=>message='تمت إضافة فرد العائلة.');_loadFamily();}
    on ApiException catch(e){setState(()=>message=e.message);}catch(_){setState(()=>message='تعذرت الإضافة.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> addMedication()async{
    final m=medicine.text.trim(),d=dose.text.trim(),t=time.text.trim();
    if(m.isEmpty||d.isEmpty||t.isEmpty){setState(()=>message='أدخل اسم الدواء والجرعة والوقت.');return;}if(!RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d
    setState((){busy=true;message='';});
    try{
      final response=await api.post('/api/v1/medication-plans',body:{'medicine':m,'dose':d,'time':t,if(medicationFamilyId!=null)'familyMemberId':medicationFamilyId});
      medicine.clear();dose.clear();time.clear();
      final item=response['item'];var reminder='تم حفظ خطة الدواء.';
      if(item is Map&&item['id']!=null){try{await MedicationReminderService.schedule(id:item['id'].toString(),medicine:m,time:t);}catch(_){reminder='تم حفظ الخطة، لكن تعذر تفعيل التنبيه. تحقق من أذونات الإشعارات.';}}
      if(mounted)setState(()=>message=reminder);
    }
    on ApiException catch(e){setState(()=>message=e.message);}catch(_){setState(()=>message='تعذر حفظ الخطة.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> setMedicationState(String id,bool active,bool archived,{String medicine='',String time=''})async{
    try{
      await api.patch('/api/v1/medication-plans/$id',body:{'active':active,'archived':archived});
      if(active&&!archived){await MedicationReminderService.schedule(id:id,medicine:medicine,time:time);}else{await MedicationReminderService.cancel(id);}
      if(mounted)setState(()=>message='تم تحديث الخطة والتنبيه.');
    }
    on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر تحديث حالة الدواء.');}
  }
  Future<void> deleteFamily(String id)async{try{await api.delete('/api/v1/family-members/$id');if(mounted)setState(()=>message='تم حذف فرد العائلة.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حذف الملف.');}}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('العائلة والأدوية'),bottom:TabBar(controller:tabs,tabs:const[Tab(icon:Icon(Icons.family_restroom),text:'العائلة'),Tab(icon:Icon(Icons.medication_outlined),text:'أدويتي')])),
    body:Column(children:[if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),Expanded(child:TabBarView(controller:tabs,children:[_familyTab(),_medicationTab()]))]));
  Widget _familyTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('أضف أفراد العائلة لإدارة بياناتهم التعريفية ضمن حسابك.'),const SizedBox(height:12),
    TextField(controller:name,decoration:const InputDecoration(labelText:'اسم فرد العائلة')),const SizedBox(height:8),
    TextField(controller:relation,decoration:const InputDecoration(labelText:'صلة القرابة')),const SizedBox(height:8),
    FilledButton(onPressed:busy?null:addFamily,child:const Text('إضافة فرد')),const Divider(height:28),
    FutureBuilder<List<Map<String,dynamic>>>(future:load('/api/v1/family-members'),builder:(context,s){
      if(s.hasError)return const Text('تعذر تحميل أفراد العائلة.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لم تضف أفراداً بعد.');
      return Column(children:s.data!.map((d)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text((d['name']??'').toString()),subtitle:Text((d['relation']??'').toString()),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FamilyHealthProfilePage(familyMemberId:d['id'].toString(),name:(d['name']??'').toString()))),trailing:IconButton(tooltip:'حذف',icon:const Icon(Icons.delete_outline),onPressed:()=>deleteFamily(d['id'].toString()))))).toList());
    })]);
  Widget _medicationTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('سجّل خطة الدواء كما وصفها الطبيب. لا تغيّر الجرعة أو توقيت الدواء دون الرجوع للطبيب أو الصيدلي.'),const SizedBox(height:12),
    TextField(controller:medicine,decoration:const InputDecoration(labelText:'اسم الدواء')),const SizedBox(height:8),
    TextField(controller:dose,decoration:const InputDecoration(labelText:'الجرعة')),const SizedBox(height:8),
    TextField(controller:time,decoration:const InputDecoration(labelText:'وقت التناول (مثال 08:00)')),const SizedBox(height:8),
    DropdownButtonFormField<String?>(initialValue:medicationFamilyId,decoration:const InputDecoration(labelText:'لمن هذه الخطة؟'),items:[const DropdownMenuItem<String?>(value:null,child:Text('لي أنا')),...familyMembers.map((m)=>DropdownMenuItem<String?>(value:m['id'].toString(),child:Text((m['name']??'فرد العائلة').toString())))],onChanged:busy?(v){}:(v)=>setState(()=>medicationFamilyId=v)),const SizedBox(height:8),
    FilledButton(onPressed:busy?null:addMedication,child:const Text('حفظ خطة الدواء')),const SizedBox(height:8),
    const Text('يُجدول التطبيق تذكيراً يومياً على هذا الجهاز عند تفعيل الخطة والسماح بالإشعارات. التذكير المحلي لا يغني عن اتباع وصف الطبيب.'),const Divider(height:28),
    FutureBuilder<List<Map<String,dynamic>>>(future:load('/api/v1/medication-plans'),builder:(context,s){
      if(s.hasError)return const Text('تعذر تحميل خطط الأدوية.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لا توجد خطط أدوية محفوظة.');
      return Column(children:s.data!.map((d){final archived=d['archived']==true,active=d['active']==true;return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.medication)),title:Text((d['medicine']??'دواء').toString()),subtitle:Text('${d['dose']??''} • ${d['time']??''}${(d['familyMemberName']??'').toString().isNotEmpty?' • ${d['familyMemberName']}':''}${archived?' • مؤرشف':''}'),trailing:archived?const Icon(Icons.archive_outlined):Switch(value:active,onChanged:(v)=>setMedicationState(d['id'].toString(),v,false,medicine:(d['medicine']??'دواء').toString(),time:(d['time']??'08:00').toString())),onLongPress:archived?null:()=>setMedicationState(d['id'].toString(),false,true,medicine:(d['medicine']??'دواء').toString(),time:(d['time']??'08:00').toString())));}).toList());
    })]);
}
).hasMatch(t)){setState(()=>message='اكتب الوقت بصيغة 08:30.');return;}
    setState((){busy=true;message='';});
    try{
      final response=await api.post('/api/v1/medication-plans',body:{'medicine':m,'dose':d,'time':t,if(medicationFamilyId!=null)'familyMemberId':medicationFamilyId});
      medicine.clear();dose.clear();time.clear();
      final item=response['item'];var reminder='تم حفظ خطة الدواء.';
      if(item is Map&&item['id']!=null){try{await MedicationReminderService.schedule(id:item['id'].toString(),medicine:m,time:t);}catch(_){reminder='تم حفظ الخطة، لكن تعذر تفعيل التنبيه. تحقق من أذونات الإشعارات.';}}
      if(mounted)setState(()=>message=reminder);
    }
    on ApiException catch(e){setState(()=>message=e.message);}catch(_){setState(()=>message='تعذر حفظ الخطة.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> setMedicationState(String id,bool active,bool archived,{String medicine='',String time=''})async{
    try{
      await api.patch('/api/v1/medication-plans/$id',body:{'active':active,'archived':archived});
      if(active&&!archived){await MedicationReminderService.schedule(id:id,medicine:medicine,time:time);}else{await MedicationReminderService.cancel(id);}
      if(mounted)setState(()=>message='تم تحديث الخطة والتنبيه.');
    }
    on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر تحديث حالة الدواء.');}
  }
  Future<void> deleteFamily(String id)async{try{await api.delete('/api/v1/family-members/$id');if(mounted)setState(()=>message='تم حذف فرد العائلة.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حذف الملف.');}}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('العائلة والأدوية'),bottom:TabBar(controller:tabs,tabs:const[Tab(icon:Icon(Icons.family_restroom),text:'العائلة'),Tab(icon:Icon(Icons.medication_outlined),text:'أدويتي')])),
    body:Column(children:[if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),Expanded(child:TabBarView(controller:tabs,children:[_familyTab(),_medicationTab()]))]));
  Widget _familyTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('أضف أفراد العائلة لإدارة بياناتهم التعريفية ضمن حسابك.'),const SizedBox(height:12),
    TextField(controller:name,decoration:const InputDecoration(labelText:'اسم فرد العائلة')),const SizedBox(height:8),
    TextField(controller:relation,decoration:const InputDecoration(labelText:'صلة القرابة')),const SizedBox(height:8),
    FilledButton(onPressed:busy?null:addFamily,child:const Text('إضافة فرد')),const Divider(height:28),
    FutureBuilder<List<Map<String,dynamic>>>(future:load('/api/v1/family-members'),builder:(context,s){
      if(s.hasError)return const Text('تعذر تحميل أفراد العائلة.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لم تضف أفراداً بعد.');
      return Column(children:s.data!.map((d)=>Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text((d['name']??'').toString()),subtitle:Text((d['relation']??'').toString()),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>FamilyHealthProfilePage(familyMemberId:d['id'].toString(),name:(d['name']??'').toString()))),trailing:IconButton(tooltip:'حذف',icon:const Icon(Icons.delete_outline),onPressed:()=>deleteFamily(d['id'].toString()))))).toList());
    })]);
  Widget _medicationTab()=>ListView(padding:const EdgeInsets.all(16),children:[
    const Text('سجّل خطة الدواء كما وصفها الطبيب. لا تغيّر الجرعة أو توقيت الدواء دون الرجوع للطبيب أو الصيدلي.'),const SizedBox(height:12),
    TextField(controller:medicine,decoration:const InputDecoration(labelText:'اسم الدواء')),const SizedBox(height:8),
    TextField(controller:dose,decoration:const InputDecoration(labelText:'الجرعة')),const SizedBox(height:8),
    TextField(controller:time,decoration:const InputDecoration(labelText:'وقت التناول (مثال 08:00)')),const SizedBox(height:8),
    DropdownButtonFormField<String?>(initialValue:medicationFamilyId,decoration:const InputDecoration(labelText:'لمن هذه الخطة؟'),items:[const DropdownMenuItem<String?>(value:null,child:Text('لي أنا')),...familyMembers.map((m)=>DropdownMenuItem<String?>(value:m['id'].toString(),child:Text((m['name']??'فرد العائلة').toString())))],onChanged:busy?(v){}:(v)=>setState(()=>medicationFamilyId=v)),const SizedBox(height:8),
    FilledButton(onPressed:busy?null:addMedication,child:const Text('حفظ خطة الدواء')),const SizedBox(height:8),
    const Text('يُجدول التطبيق تذكيراً يومياً على هذا الجهاز عند تفعيل الخطة والسماح بالإشعارات. التذكير المحلي لا يغني عن اتباع وصف الطبيب.'),const Divider(height:28),
    FutureBuilder<List<Map<String,dynamic>>>(future:load('/api/v1/medication-plans'),builder:(context,s){
      if(s.hasError)return const Text('تعذر تحميل خطط الأدوية.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لا توجد خطط أدوية محفوظة.');
      return Column(children:s.data!.map((d){final archived=d['archived']==true,active=d['active']==true;return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.medication)),title:Text((d['medicine']??'دواء').toString()),subtitle:Text('${d['dose']??''} • ${d['time']??''}${(d['familyMemberName']??'').toString().isNotEmpty?' • ${d['familyMemberName']}':''}${archived?' • مؤرشف':''}'),trailing:archived?const Icon(Icons.archive_outlined):Switch(value:active,onChanged:(v)=>setMedicationState(d['id'].toString(),v,false,medicine:(d['medicine']??'دواء').toString(),time:(d['time']??'08:00').toString())),onLongPress:archived?null:()=>setMedicationState(d['id'].toString(),false,true,medicine:(d['medicine']??'دواء').toString(),time:(d['time']??'08:00').toString())));}).toList());
    })]);
}
