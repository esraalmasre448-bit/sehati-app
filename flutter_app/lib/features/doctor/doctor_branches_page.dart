import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorBranchesPage extends StatefulWidget {
 const DoctorBranchesPage({super.key});
 @override State<DoctorBranchesPage> createState()=>_DoctorBranchesPageState();
}
class _DoctorBranchesPageState extends State<DoctorBranchesPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;
 final name=TextEditingController(),city=TextEditingController(),address=TextEditingController(),phone=TextEditingController(),mapUrl=TextEditingController();
 final Set<int> days={1,2,3,4,5,6,7};int start=9,end=17,slot=30,capacity=30;bool saving=false;String message='';
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){for(final c in [name,city,address,phone,mapUrl]){c.dispose();}api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctor/branches');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 void reload()=>setState(()=>future=_load());
 Map<String,dynamic> _schedule(Set<int> selected,int from,int to,int minutes,int limit)=>{for(var d=1;d<=7;d++) '$d':selected.contains(d)?{'enabled':true,'startHour':from,'endHour':to,'slotMinutes':minutes,'dailyCapacity':limit}:{'enabled':false}};
 Future<void> add()async{
  if(city.text.trim().isEmpty||address.text.trim().isEmpty||days.isEmpty||end<=start){setState(()=>message='أدخل المدينة والعنوان وحدد أياماً وساعات صحيحة.');return;}
  setState(()=>saving=true);
  try{await api.post('/api/v1/doctor/branches',body:{'name':name.text.trim(),'city':city.text.trim(),'address':address.text.trim(),'phone':phone.text.trim(),'mapUrl':mapUrl.text.trim(),'active':true,'isPrimary':false,'workingHours':_schedule(days,start,end,slot,capacity)});name.clear();city.clear();address.clear();phone.clear();mapUrl.clear();setState(()=>message='تمت إضافة الفرع وجدول دوامه.');reload();}
  on ApiException catch(e){setState(()=>message=e.message);}catch(_){setState(()=>message='تعذرت إضافة الفرع.');}finally{if(mounted)setState(()=>saving=false);}
 }
 Future<void> editSchedule(Map<String,dynamic> branch)async{
  final raw=branch['workingHours'] is Map?Map<String,dynamic>.from(branch['workingHours'] as Map):<String,dynamic>{};
  final active=raw.entries.where((e)=>e.value is Map&&(e.value as Map)['enabled']==true).toList();
  final Map? first=active.isEmpty?null:active.first.value as Map;
  final selected=<int>{...active.map((e)=>int.tryParse(e.key)).whereType<int>()};
  final a=TextEditingController(text:'${first?['startHour']??start}'),b=TextEditingController(text:'${first?['endHour']??end}'),m=TextEditingController(text:'${first?['slotMinutes']??slot}'),c=TextEditingController(text:'${first?['dailyCapacity']??capacity}');
  final save=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:const Text('جدول دوام الفرع'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   Wrap(spacing:4,children:[for(var d=1;d<=7;d++)FilterChip(label:Text(['','الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد'][d]),selected:selected.contains(d),onSelected:(v)=>refresh(()=>v?selected.add(d):selected.remove(d)))]),
   TextField(controller:a,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'بداية الدوام (0–23)')),
   TextField(controller:b,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'نهاية الدوام (1–24)')),
   TextField(controller:m,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'مدة الموعد (10–180 دقيقة)')),
   TextField(controller:c,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'الحد اليومي (1–500)')),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))])));
  if(save==true){final from=int.tryParse(a.text),to=int.tryParse(b.text),step=int.tryParse(m.text),limit=int.tryParse(c.text);
   if(selected.isEmpty||from==null||to==null||step==null||limit==null||from<0||from>23||to<1||to>24||to<=from||step<10||step>180||limit<1||limit>500){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('جدول الدوام غير صالح.')));}
   else{try{await api.put('/api/v1/doctor/branches/${branch['id']}',body:{'workingHours':_schedule(selected,from,to,step,limit)});reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
  }
  a.dispose();b.dispose();m.dispose();c.dispose();
 }
 Future<void> primary(String id)async{try{await api.put('/api/v1/doctor/branches/$id',body:{'isPrimary':true});reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 Future<void> setActive(String id,bool active)async{try{await api.put('/api/v1/doctor/branches/$id',body:{'active':active});reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}\n Future<void> remove(String id)async{try{await api.delete('/api/v1/doctor/branches/$id');reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:c,decoration:InputDecoration(labelText:label)));
 Widget stepper(String label,int value,int min,int max,ValueChanged<int> onChanged)=>Row(children:[Expanded(child:Text(label)),IconButton(onPressed:value>min?()=>onChanged(value-1):null,icon:const Icon(Icons.remove_circle_outline)),Text('$value'),IconButton(onPressed:value<max?()=>onChanged(value+1):null,icon:const Icon(Icons.add_circle_outline))]);
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('فروع العيادة'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:ListView(padding:const EdgeInsets.all(14),children:[
  const Text('أضف مواقع العيادات وحدد لكل فرع أيام وساعات الاستقبال وسعة الحجوزات.'),const SizedBox(height:12),field(name,'اسم الفرع (اختياري)'),field(city,'المدينة'),field(address,'العنوان'),field(phone,'رقم التواصل'),field(mapUrl,'رابط خرائط Google (اختياري)'),
  const Text('أيام دوام الفرع'),Wrap(spacing:4,children:[for(var d=1;d<=7;d++)FilterChip(label:Text(['','الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد'][d]),selected:days.contains(d),onSelected:(v)=>setState(()=>v?days.add(d):days.remove(d)))]),
  stepper('بداية الدوام',start,0,23,(v)=>setState(()=>start=v)),stepper('نهاية الدوام',end,1,24,(v)=>setState(()=>end=v)),stepper('مدة الموعد',slot,10,180,(v)=>setState(()=>slot=v)),stepper('الحد اليومي',capacity,1,500,(v)=>setState(()=>capacity=v)),
  FilledButton(onPressed:saving?null:add,child:Text(saving?'جارٍ الحفظ...':'إضافة فرع مع جدول الدوام')),if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),const Divider(height:28),
  FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Text('تعذر تحميل الفروع.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لم تضف فروعاً بعد.');return Column(children:s.data!.map((branch){final id=(branch['id']??'').toString(),isPrimary=branch['isPrimary']==true;final schedule=branch['workingHours'] is Map?Map<String,dynamic>.from(branch['workingHours'] as Map):<String,dynamic>{};final activeDays=schedule.entries.where((e)=>e.value is Map&&(e.value as Map)['enabled']==true).map((e)=>e.key).join('، ');return Card(child:ListTile(leading:Switch(value:branch['active']!=false,onChanged:(v)=>setActive(id,v)),title:Text((branch['name']??branch['city']??'فرع').toString()),subtitle:Text('${branch['city']??''} • ${branch['address']??''}\nرابط الخريطة: ${branch['mapUrl']??'غير محدد'} • أيام الدوام: ${activeDays.isEmpty?'غير محددة':activeDays}'),isThreeLine:true,trailing:PopupMenuButton<String>(onSelected:(v){if(v=='primary')primary(id);else if(v=='delete')remove(id);else if(v=='schedule')editSchedule(branch);},itemBuilder:(_)=>[const PopupMenuItem(value:'schedule',child:Text('تعديل جدول الدوام')),if(!isPrimary)const PopupMenuItem(value:'primary',child:Text('تعيين كرئيسي')),const PopupMenuItem(value:'delete',child:Text('حذف الفرع'))])));}).toList());}),
 ]));
}
