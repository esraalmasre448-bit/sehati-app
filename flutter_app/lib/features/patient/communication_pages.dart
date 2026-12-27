import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/notifications/notification_event_hub.dart';
import '../../core/notifications/unifiedpush_settings_card.dart';
import '../../core/audio/booking_sound_cues.dart';
import '../../core/api/api_client.dart';
import '../../data/sehati_data.dart';
import 'doctor_avatar.dart';

class ConversationListPage extends StatefulWidget {
 const ConversationListPage({super.key,required this.userId});
 final String userId;
 @override State<ConversationListPage> createState()=>_ConversationListPageState();
}
class _ConversationListPageState extends State<ConversationListPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=SehatiData.conversations().first;}
 void reload()=>setState(()=>future=SehatiData.conversations().first);
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('محادثاتي'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل المحادثات.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد محادثات بعد. يمكنك بدء محادثة من ملف الطبيب.'));
  return ListView.builder(itemCount:s.data!.length,itemBuilder:(context,i){final c=s.data![i];final id=(c['id']??'').toString();final unread=(c['unreadCount'] as num?)?.toInt()??0;return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text((c['otherName']??'مستخدم صحتي').toString()),subtitle:Text((c['lastMessage']??'ابدأ المحادثة').toString(),maxLines:1,overflow:TextOverflow.ellipsis),trailing:unread>0?CircleAvatar(radius:12,child:Text('$unread',style:const TextStyle(fontSize:11))):const Icon(Icons.chevron_left),onTap:()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationPage(conversationId:id,userId:widget.userId,title:(c['otherName']??'محادثة').toString())));if(mounted)reload();}));});
 }));
}

class ConversationPage extends StatefulWidget {
 const ConversationPage({super.key,required this.conversationId,required this.userId,this.title='المحادثة'});
 final String conversationId,userId,title;
 @override State<ConversationPage> createState()=>_ConversationPageState();
}
class _ConversationPageState extends State<ConversationPage>{
 final input=TextEditingController();late Future<List<Map<String,dynamic>>> future;bool sending=false;
 @override void initState(){super.initState();future=SehatiData.messages(widget.conversationId);}
 @override void dispose(){input.dispose();super.dispose();}
 Future<void> refresh()async{setState(()=>future=SehatiData.messages(widget.conversationId));await future;}
 Future<void> send()async{final body=input.text.trim();if(body.isEmpty||sending)return;setState(()=>sending=true);try{await SehatiData.sendMessage(widget.conversationId,body);input.clear();await refresh();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر إرسال الرسالة.')));}finally{if(mounted)setState(()=>sending=false);}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:Column(children:[
  Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الرسائل.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('ابدأ بإرسال أول رسالة.'));return RefreshIndicator(onRefresh:refresh,child:ListView(padding:const EdgeInsets.all(12),children:s.data!.map((m){final mine=(m['senderId']??'').toString()==widget.userId;return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(constraints:const BoxConstraints(maxWidth:320),margin:const EdgeInsets.symmetric(vertical:5),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:mine?Theme.of(context).colorScheme.primaryContainer:Colors.white,borderRadius:BorderRadius.circular(16)),child:Text((m['body']??'').toString())));}).toList()));})),
  SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[Expanded(child:TextField(controller:input,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'اكتب رسالتك'))),const SizedBox(width:8),IconButton.filled(onPressed:sending?null:send,icon:sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send))])))
 ]));
}

class NotificationsPage extends StatefulWidget {const NotificationsPage({super.key});@override State<NotificationsPage> createState()=>_NotificationsPageState();}
class _NotificationsPageState extends State<NotificationsPage>{
 late Future<List<Map<String,dynamic>>> future;
 StreamSubscription<Map<String,dynamic>>? _events;
 final List<Map<String,dynamic>> _liveEvents=[];
 @override void initState(){super.initState();future=_load();_events=notificationEventHub.events.listen(_receive);}
 Future<List<Map<String,dynamic>>> _load()async{final rows=await SehatiData.notifications().first;for(final n in rows){final data=n['data'];if(n['readAt']==null&&data is Map&&data['soundKey']=='booking_accepted'){BookingSoundCues.playNotificationOnce((n['id']??'').toString(),'booking_accepted');}}return rows;}
 void _receive(Map<String,dynamic> item){
  if(item['_event']=='ready'){
   if(mounted)setState(()=>future=_load());
   return;
  }
  final id=(item['id']??'').toString();
  if(id.isEmpty||_liveEvents.any((e)=>(e['id']??'').toString()==id))return;
  if(!mounted)return;
  setState(() {
   _liveEvents.insert(0,item);
   if(_liveEvents.length>200)_liveEvents.removeLast();
  });
  final data=item['data'];
  if(data is Map&&data['soundKey']=='booking_accepted'){
   BookingSoundCues.playNotificationOnce(id,'booking_accepted');
  }
 }
 void reload()=>setState(()=>future=_load());
 Future<void> _markRead(String id) async {
  try {
   await SehatiData.markNotificationRead(id);
   if(!mounted)return;
   setState(() {
    final index=_liveEvents.indexWhere((event)=>(event['id']??'').toString()==id);
    if(index>=0)_liveEvents[index]={..._liveEvents[index],'readAt':DateTime.now().toIso8601String()};
    future=_load();
   });
  } catch (_) {
   if(mounted)ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content:Text('تعذر تحديث حالة الإشعار. حاول مجدداً.')),
   );
  }
 }
 @override void dispose(){_events?.cancel();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('الإشعارات'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل الإشعارات.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  final liveIds=_liveEvents.map((e)=>(e['id']??'').toString()).toSet();
  final rows=[..._liveEvents,...s.data!.where((e)=>!liveIds.contains((e['id']??'').toString()))];
  if(rows.isEmpty)return ListView(children:[const UnifiedPushSettingsCard(),const Padding(padding:EdgeInsets.all(24),child:Center(child:Text('لا توجد إشعارات.')))]);
  return ListView(children:[const UnifiedPushSettingsCard(),...rows.map((n){final id=(n['id']??'').toString(),read=n['readAt']!=null;return ListTile(leading:Icon(read?Icons.notifications_none:Icons.notifications_active),title:Text((n['title']??'').toString(),style:TextStyle(fontWeight:read?FontWeight.normal:FontWeight.bold)),subtitle:Text((n['body']??'').toString()),onTap:read?null:()=>_markRead(id));}).toList()]);
 }));
}

class FavoritesPage extends StatefulWidget {const FavoritesPage({super.key});@override State<FavoritesPage> createState()=>_FavoritesPageState();}
class _FavoritesPageState extends State<FavoritesPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=SehatiData.favorites();}
 void reload()=>setState(()=>future=SehatiData.favorites());
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('أطبائي المفضلون'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل المفضلة.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لم تضف أطباء إلى المفضلة بعد.'));
  return ListView(children:s.data!.map((d){final id=(d['doctorId']??'').toString();return ListTile(leading:DoctorAvatar(photo:d['photo']?.toString(),name:(d['name']??'طبيب').toString(),radius:25),title:Text((d['name']??'طبيب').toString()),subtitle:Text('${d['specialty']??''} • ${d['city']??''}'),trailing:IconButton(icon:const Icon(Icons.favorite,color:Colors.red),onPressed:()async{await SehatiData.removeFavorite(id);reload();}));}).toList());
 }));
}
class VisitSummariesPage extends StatefulWidget {const VisitSummariesPage({super.key});@override State<VisitSummariesPage> createState()=>_VisitSummariesPageState();}
class _VisitSummariesPageState extends State<VisitSummariesPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=SehatiData.visitSummaries();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملخصات الزيارات')),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل ملخصات الزيارات.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد ملخصات زيارات بعد.'));
  return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((v)=>Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
   if((v['diagnosis']??'').toString().isNotEmpty)Text('التشخيص: ${v['diagnosis']}'),
   if((v['summary']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text('الملخص: ${v['summary']}')),
   if((v['recommendations']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text('التوصيات: ${v['recommendations']}')),
   Padding(padding:const EdgeInsets.only(top:8),child:Text((v['createdAt']??'').toString(),style:Theme.of(context).textTheme.bodySmall))
  ])))).toList());
 }));
}
