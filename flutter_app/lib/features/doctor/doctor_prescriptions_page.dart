import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorPrescriptionsPage extends StatefulWidget {
  const DoctorPrescriptionsPage({super.key});
  @override State<DoctorPrescriptionsPage> createState()=>_DoctorPrescriptionsPageState();
}
class _DoctorPrescriptionsPageState extends State<DoctorPrescriptionsPage> {
  final ApiClient api=ApiClient();
  late Future<List<Map<String,dynamic>>> future;
  bool busy=false;
  @override void initState(){super.initState();future=_load();}
  @override void dispose(){api.close();super.dispose();}
  Future<List<Map<String,dynamic>>> _load()async{
    final r=await api.get('/api/v1/doctor/prescriptions');
    final v=r['items'];
    return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];
  }
  void _reload()=>setState(()=>future=_load());
  Future<void> _hide(String id)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('إخفاء الوصفة؟'),
      content:const Text('ستختفي من قائمة الطبيب فقط، وستبقى ظاهرة للمريض.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إخفاء'))],
    ));
    if(ok!=true||busy)return;
    setState(()=>busy=true);
    try{
      await api.delete('/api/v1/doctor/prescriptions/$id');
      if(mounted){_reload();ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم إخفاء الوصفة من قائمتك فقط.')));}
    }on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر إخفاء الوصفة.')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('الوصفات التي أصدرتها'),actions:[IconButton(onPressed:_reload,icon:const Icon(Icons.refresh))]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
      if(s.hasError)return const Center(child:Text('تعذر تحميل الوصفات.'));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      if(s.data!.isEmpty)return const Center(child:Text('لم تصدر وصفات بعد.'));
      return RefreshIndicator(onRefresh:()async=>_reload(),child:ListView(padding:const EdgeInsets.all(12),children:s.data!.map((p){
        final id=(p['id']??'').toString();
        final items=p['items'] is List?(p['items'] as List):const [];
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[const Icon(Icons.receipt_long,color:Color(0xff6c3fc5)),const SizedBox(width:8),
            Expanded(child:Text((p['patientName']??'المريض').toString(),style:const TextStyle(fontWeight:FontWeight.bold))),
            IconButton(tooltip:'إخفاء من قائمتي فقط',onPressed:busy?null:()=>_hide(id),icon:const Icon(Icons.visibility_off_outlined)),
          ]),
          Text((p['kind']??'rx')=='lab'?'طلب تحاليل':'وصفة دوائية',
            style:const TextStyle(fontWeight:FontWeight.w600)),
          if((p['diagnosis']??'').toString().isNotEmpty)Text((p['diagnosis']).toString()),
          if((p['documentText']??'').toString().isNotEmpty)
            Padding(padding:const EdgeInsets.only(top:6),child:Text((p['documentText']).toString())),
          if((p['instructions']??'').toString().isNotEmpty)Text((p['instructions']).toString()),
          for(final item in items.whereType<Map>())Padding(padding:const EdgeInsets.only(top:6),child:Text('• ${item['medicine']??''} — ${item['dose']??''} • ${item['frequency']??''} • ${item['duration']??''}')),
          Padding(padding:const EdgeInsets.only(top:8),child:Text((p['createdAt']??'').toString(),style:Theme.of(context).textTheme.bodySmall)),
        ])));
      }).toList()));
    }),
  );
}
