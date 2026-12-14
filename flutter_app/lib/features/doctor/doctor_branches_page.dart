import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorBranchesPage extends StatefulWidget {const DoctorBranchesPage({super.key});@override State<DoctorBranchesPage> createState()=>_DoctorBranchesPageState();}
class _DoctorBranchesPageState extends State<DoctorBranchesPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;
 final name=TextEditingController(),city=TextEditingController(),address=TextEditingController(),phone=TextEditingController();bool saving=false;String message='';
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){for(final c in [name,city,address,phone]){c.dispose();}api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctor/branches');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 void reload()=>setState(()=>future=_load());
 Future<void> add()async{if(city.text.trim().isEmpty||address.text.trim().isEmpty){setState(()=>message='المدينة والعنوان مطلوبان.');return;}setState(()=>saving=true);try{await api.post('/api/v1/doctor/branches',body:{'name':name.text.trim(),'city':city.text.trim(),'address':address.text.trim(),'phone':phone.text.trim(),'isPrimary':false});name.clear();city.clear();address.clear();phone.clear();setState(()=>message='تمت إضافة الفرع.');reload();}on ApiException catch(e){setState(()=>message=e.message);}catch(_){setState(()=>message='تعذرت إضافة الفرع.');}finally{if(mounted)setState(()=>saving=false);}}
 Future<void> primary(String id)async{try{await api.put('/api/v1/doctor/branches/$id',body:{'isPrimary':true});reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 Future<void> remove(String id)async{try{await api.delete('/api/v1/doctor/branches/$id');reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('فروع العيادة'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(14),children:[
  const Text('أضف مواقع العيادات التي تستقبل فيها المرضى. يمكنك تحديد فرع رئيسي واحد.'),const SizedBox(height:12),
  field(name,'اسم الفرع (اختياري)'),field(city,'المدينة'),field(address,'العنوان'),field(phone,'رقم التواصل'),
  FilledButton(onPressed:saving?null:add,child:Text(saving?'جارٍ الحفظ...':'إضافة فرع')),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),
  const Divider(height:28),
  FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Text('تعذر تحميل الفروع.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لم تضف فروعاً بعد.');return Column(children:s.data!.map((b){final id=(b['id']??'').toString(),isPrimary=b['isPrimary']==true;return Card(child:ListTile(leading:Icon(isPrimary?Icons.star:Icons.location_on_outlined),title:Text((b['name']??b['city']??'فرع').toString()),subtitle:Text('${b['city']??''} • ${b['address']??''}'),trailing:PopupMenuButton<String>(onSelected:(v)=>v=='primary'?primary(id):remove(id),itemBuilder:(_)=>[if(!isPrimary)const PopupMenuItem(value:'primary',child:Text('تعيين كرئيسي')),const PopupMenuItem(value:'delete',child:Text('حذف الفرع'))])));}).toList());})
 ]));
}
