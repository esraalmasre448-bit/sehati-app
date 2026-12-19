import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorAnalyticsPage extends StatefulWidget {const DoctorAnalyticsPage({super.key});@override State<DoctorAnalyticsPage> createState()=>_DoctorAnalyticsPageState();}
class _DoctorAnalyticsPageState extends State<DoctorAnalyticsPage>{
 final api=ApiClient();late Future<Map<String,dynamic>> future;
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<Map<String,dynamic>> _load()async=>api.get('/api/v1/doctor/analytics');
 void reload()=>setState(()=>future=_load());
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('إحصائيات العيادة'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<Map<String,dynamic>>(future:future,builder:(context,s){
  if(s.hasError){final e=s.error;return Center(child:Text(e is ApiException?e.message:'تعذر تحميل الإحصائيات.'));}
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  final summary=s.data!['summary'] is Map?Map<String,dynamic>.from(s.data!['summary']):<String,dynamic>{};
  final daily=s.data!['daily'] is List?(s.data!['daily'] as List).whereType<Map>().toList():<Map>[];
  final revenue=s.data!['revenueByCurrency'] is List?(s.data!['revenueByCurrency'] as List).whereType<Map>().toList():<Map>[];
  return ListView(padding:const EdgeInsets.all(16),children:[
   Text('الفترة: ${s.data!['from']??''} — ${s.data!['to']??''}'),
   const SizedBox(height:12),
   GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.9,children:[
    _metric('إجمالي المواعيد',summary['total']),
    _metric('بانتظار الموافقة',summary['pending']),
    _metric('مؤكدة',summary['confirmed']),
    _metric('مكتملة',summary['completed']),
    _metric('ملغاة',summary['cancelled']),
    _metric('المرضى',summary['uniquePatients']),
   ]),
   const SizedBox(height:16),Text('المبالغ التي سجلتها يدوياً',style:Theme.of(context).textTheme.titleMedium),
   const Text('هذه مبالغ أدخلها الطبيب بعد استلامها، وليست تحققاً إلكترونياً من الدفع.'),
   if(revenue.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('لا توجد مبالغ مسجلة في هذه الفترة.')),
   ...revenue.map((r)=>ListTile(leading:const Icon(Icons.payments_outlined),title:Text('${r['amount']??0} ${r['currency']??''}'),subtitle:Text('عدد المواعيد: ${r['appointments']??0}'))),
   const SizedBox(height:16),Text('النشاط اليومي',style:Theme.of(context).textTheme.titleMedium),
   if(daily.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('لا توجد مواعيد في هذه الفترة.')),
   ...daily.map((d)=>ListTile(leading:const Icon(Icons.calendar_today_outlined),title:Text((d['date']??'').toString()),subtitle:Text('مكتملة: ${d['completed']??0}'),trailing:Text('${d['total']??0} موعد'))),
  ]);
 }));
 Widget _metric(String label,dynamic value)=>Card(child:Padding(padding:const EdgeInsets.all(10),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text((value??0).toString(),style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:12))])));
}
