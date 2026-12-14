import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorDashboardPage extends StatefulWidget {
  const DoctorDashboardPage({super.key,required this.onLogout});
  final Future<void> Function() onLogout;
  @override State<DoctorDashboardPage> createState()=>_DoctorDashboardPageState();
}
class _DoctorDashboardPageState extends State<DoctorDashboardPage>{
  final ApiClient api=ApiClient();
  late Future<List<Map<String,dynamic>>> appointments;
  @override void initState(){super.initState();appointments=_load();}
  Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctor/appointments');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
  void _refresh()=>setState(()=>appointments=_load());
  Future<void> _change(String id,String status)async{
    try{await api.patch('/api/v1/doctor/appointments/$id/status',body:{'status':status});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تحديث حالة الموعد.')));_refresh();}}
    on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر التحديث.')));}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('لوحة الطبيب'),actions:[IconButton(onPressed:widget.onLogout,icon:const Icon(Icons.logout),tooltip:'تسجيل الخروج')]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:appointments,builder:(context,s){
      if(s.hasError){final error=s.error;return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Text('تعذر تحميل المواعيد.'),if(error is ApiException)Text(error.message),TextButton(onPressed:_refresh,child:const Text('إعادة المحاولة'))])));}
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      final docs=s.data!;final pending=docs.where((d)=>d['status']=='PENDING').length;final confirmed=docs.where((d)=>d['status']=='CONFIRMED').length;
      return RefreshIndicator(onRefresh:()async=>_refresh(),child:ListView(padding:const EdgeInsets.all(16),children:[
        Text('إدارة مواعيد المرضى',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),
        Row(children:[Expanded(child:_metric('بانتظار الموافقة',pending.toString())),const SizedBox(width:8),Expanded(child:_metric('مؤكدة',confirmed.toString())),const SizedBox(width:8),Expanded(child:_metric('الإجمالي',docs.length.toString()))]),
        const SizedBox(height:18),if(docs.isEmpty)const Text('لا توجد مواعيد حالياً.'),
        ...docs.map((a){final status=(a['status']??'').toString(),id=(a['id']??'').toString();return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((a['patientName']??'مريض').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
          Text('${a['date']??''} • ${a['time']??''} • الدور ${a['number']??'-'}'),
          if((a['note']??'').toString().isNotEmpty)Text('ملاحظة: ${a['note']}'),Text('الحالة: $status'),const SizedBox(height:8),
          Wrap(spacing:8,children:[
            if(status=='PENDING')FilledButton(onPressed:()=>_change(id,'confirmed'),child:const Text('تأكيد')),
            if(status=='PENDING'||status=='CONFIRMED')OutlinedButton(onPressed:()=>_change(id,'cancelled'),child:const Text('إلغاء')),
            if(status=='CONFIRMED')FilledButton.tonal(onPressed:()=>_change(id,'done'),child:const Text('إنهاء الزيارة')),
          ])
        ])));})
      ]));
    }));
  static Widget _metric(String label,String value)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:11))])));
}
