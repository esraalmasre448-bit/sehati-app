import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorBookingRequestsPage extends StatefulWidget {
  const DoctorBookingRequestsPage({super.key});
  @override State<DoctorBookingRequestsPage> createState()=>_DoctorBookingRequestsPageState();
}
class _DoctorBookingRequestsPageState extends State<DoctorBookingRequestsPage> {
  final ApiClient api=ApiClient();
  late Future<List<Map<String,dynamic>>> future;
  final Set<String> busyIds={};
  @override void initState(){super.initState();future=_load();}
  @override void dispose(){api.close();super.dispose();}
  Future<List<Map<String,dynamic>>> _load()async{
    final r=await api.get('/api/v1/doctor/appointments');
    final rows=r['items'];
    return rows is List?rows.whereType<Map>().map((e)=>Map<String,dynamic>.from(e))
      .where((e)=>(e['status']??'').toString().toUpperCase()=='PENDING').toList():<Map<String,dynamic>>[];
  }
  void _reload()=>setState(()=>future=_load());
  Future<void> _change(String id,String status)async{
    if(busyIds.contains(id))return;
    setState(()=>busyIds.add(id));
    try{
      await api.patch('/api/v1/doctor/appointments/$id/status',body:{'status':status});
      if(mounted){_reload();ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content:Text(status=='confirmed'?'تم قبول طلب الحجز.':'تم رفض طلب الحجز.')));}
    }on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحديث طلب الحجز.')));}
    finally{if(mounted)setState(()=>busyIds.remove(id));}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('طلبات الحجز الجديدة'),actions:[IconButton(onPressed:_reload,icon:const Icon(Icons.refresh))]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
      if(s.hasError)return const Center(child:Text('تعذر تحميل طلبات الحجز.'));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      if(s.data!.isEmpty)return const Center(child:Text('لا توجد طلبات جديدة بانتظار الموافقة.'));
      return RefreshIndicator(onRefresh:()async=>_reload(),child:ListView(padding:const EdgeInsets.all(12),children:s.data!.map((a){
        final id=(a['id']??'').toString();
        return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((a['patientName']??'مريض').toString(),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16)),
          const SizedBox(height:6),
          Text('${a['date']??''} • ${a['time']??''} • الدور ${a['number']??'-'}'),
          if((a['note']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text('ملاحظة: ${a['note']}')),
          const SizedBox(height:10),
          Row(children:[
            Expanded(child:FilledButton.icon(onPressed:busyIds.contains(id)?null:()=>_change(id,'confirmed'),
              icon:const Icon(Icons.check),label:const Text('قبول'))),
            const SizedBox(width:8),
            Expanded(child:OutlinedButton.icon(onPressed:busyIds.contains(id)?null:()=>_change(id,'cancelled'),
              icon:const Icon(Icons.close),label:const Text('رفض'))),
          ]),
        ])));
      }).toList()));
    }),
  );
}
