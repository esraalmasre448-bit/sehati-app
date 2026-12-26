import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/theme/theme_controller.dart';
import 'workplace_geofence_monitor.dart';
import '../../core/audio/booking_sound_cues.dart';
import '../../core/api/api_client.dart';
import '../patient/communication_pages.dart';
import 'doctor_profile_page.dart';
import '../patient/doctor_avatar.dart';
import 'doctor_clinical_actions_page.dart';
import 'doctor_patient_files_page.dart';
import 'doctor_patients_page.dart';
import 'doctor_analytics_page.dart';
import 'doctor_prescriptions_page.dart';
import 'doctor_booking_requests_page.dart';
import 'doctor_renewal_page.dart';

class DoctorDashboardPage extends StatefulWidget {
  const DoctorDashboardPage({super.key,required this.userId,required this.onLogout});
  final String userId;
  final Future<void> Function() onLogout;
  @override State<DoctorDashboardPage> createState()=>_DoctorDashboardPageState();
}
class _DoctorDashboardPageState extends State<DoctorDashboardPage>{
  final ApiClient api=ApiClient();
  late final WorkplaceGeofenceMonitor _workplaceMonitor;
  late Future<List<Map<String,dynamic>>> appointments;
  Timer? _bookingPoll;
  final Set<String> _knownPendingIds=<String>{};
  bool _pendingBaselineReady=false,_polling=false;
  late Future<Map<String,dynamic>> queue;
  late Future<Map<String,dynamic>> doctorProfile;
  String get _today {final d=DateTime.now();return '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';}
  @override void initState(){super.initState();_workplaceMonitor=WorkplaceGeofenceMonitor(api);WidgetsBinding.instance.addPostFrameCallback((_)=>_startWorkplaceMonitoring());appointments=_load();queue=_loadQueue();doctorProfile=_loadProfile();appointments.then((rows){_knownPendingIds.addAll(rows.where((a)=>a['status']=='PENDING').map((a)=>(a['id']??'').toString()));_pendingBaselineReady=true;}).catchError((_){_pendingBaselineReady=true;});_bookingPoll=Timer.periodic(const Duration(seconds:25),(_)=>_pollNewBookingRequests());}
  Future<Map<String,dynamic>> _loadQueue()async{final r=await api.get('/api/v1/doctor/queues',query:{'date':_today});return r['queue'] is Map<String,dynamic>?Map<String,dynamic>.from(r['queue']):<String,dynamic>{'currentNumber':0,'lastNumber':0,'items':[]};}
  Future<void> _advanceQueue()async{try{final r=await api.post('/api/v1/doctor/queues/next',body:{'date':_today});final item=r['item'];if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(item is Map?'تم استدعاء ${item['patientName']??'المريض'} — الدور ${item['number']}':(r['message']??'لا يوجد مريض تالٍ').toString())));_refresh();}}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحديث الطابور.')));}}
  Future<Map<String,dynamic>> _loadProfile()async{try{final r=await api.get('/api/v1/doctor/profile');final p=r['profile'];return p is Map<String,dynamic>?Map<String,dynamic>.from(p):<String,dynamic>{};}catch(_){return <String,dynamic>{};}}
  Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctor/appointments');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
  void _refresh()=>setState((){appointments=_load();queue=_loadQueue();doctorProfile=_loadProfile();});
  Future<void> _pollNewBookingRequests()async{if(_polling)return;_polling=true;try{final rows=await _load();final ids=rows.where((a)=>a['status']=='PENDING').map((a)=>(a['id']??'').toString()).where((id)=>id.isNotEmpty).toSet();if(_pendingBaselineReady&&ids.difference(_knownPendingIds).isNotEmpty){unawaited(BookingSoundCues.play('doctor_new_booking_request'));}_knownPendingIds..clear()..addAll(ids);_pendingBaselineReady=true;if(mounted)setState(()=>appointments=Future.value(rows));}catch(_){}finally{_polling=false;}}
  Future<void> _recordPayment(Map<String,dynamic> appointment)async{
    final amount=TextEditingController();
    var currency='SYP',saving=false,error='';
    final id=(appointment['id']??'').toString();
    await showDialog<void>(context:context,builder:(dialogContext)=>StatefulBuilder(builder:(dialogContext,setDialogState)=>AlertDialog(
      title:const Text('تسجيل المبلغ المستلم'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('سجّل المبلغ الذي استلمته فعلياً. هذا إدخال يدوي وليس إثبات دفع إلكتروني.'),
        TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ')),
        DropdownButtonFormField<String>(value:currency,decoration:const InputDecoration(labelText:'العملة'),items:const[
          DropdownMenuItem(value:'SYP',child:Text('SYP')),
          DropdownMenuItem(value:'EUR',child:Text('EUR')),
          DropdownMenuItem(value:'USD',child:Text('USD')),
        ],onChanged:saving?null:(value)=>setDialogState(()=>currency=value??'SYP')),
        if(error.isNotEmpty)Padding(padding:const EdgeInsets.only(top:8),child:Text(error,style:const TextStyle(color:Colors.red))),
      ]),
      actions:[
        TextButton(onPressed:saving?null:()=>Navigator.pop(dialogContext),child:const Text('إلغاء')),
        FilledButton(onPressed:saving?null:()async{
          final value=double.tryParse(amount.text.trim().replaceAll(',','.'));
          if(value==null||value<=0||value>100000000000){setDialogState(()=>error='أدخل مبلغاً صحيحاً أكبر من صفر.');return;}
          setDialogState(()=>saving=true);
          try{
            await api.post('/api/v1/doctor/appointments/$id/payment',body:{'amount':value,'currency':currency});
            if(dialogContext.mounted)Navigator.pop(dialogContext);
            if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تسجيل المبلغ المستلم.')));_refresh();}
          }on ApiException catch(e){setDialogState(()=>error=e.message);}
          catch(_){setDialogState(()=>error='تعذر تسجيل المبلغ.');}
          finally{if(dialogContext.mounted)setDialogState(()=>saving=false);}
        },child:Text(saving?'جارٍ الحفظ...':'حفظ المبلغ')),
      ],
    )));
    amount.dispose();
  }

  Future<void> _change(String id,String status)async{
    try{await api.patch('/api/v1/doctor/appointments/$id/status',body:{'status':status});if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تحديث حالة الموعد.')));_refresh();}}
    on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
    catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر التحديث.')));}
  }
  Future<void> _logout() async {
    await _workplaceMonitor.stop();
    await widget.onLogout();
  }

  Future<void> _startWorkplaceMonitoring() async {
    try {
      if (_workplaceMonitor.hasForegroundConsent) {
        final configured = await _workplaceMonitor.hasConfiguredWorkplaces();
        if (!configured) {
          await _workplaceMonitor.clearNativeBackground();
          return;
        }
        if (_workplaceMonitor.hasBackgroundConsent) {
          await _workplaceMonitor.syncNativeBackground();
          return;
        }
        if (!mounted) return;
        final enableBackground = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('تفعيل التحقق عند إغلاق التطبيق'),
            content: const Text(
              'يمكن تفعيل اكتشاف دخولك إلى العيادة أو المشفى وخروجك منه حتى عندما لا تكون لوحة الطبيب مفتوحة. يحتاج ذلك إلى اختيار «السماح طوال الوقت» من إعدادات الموقع. لا يُرسل التطبيق مسارك أو إحداثياتك إلى الخادم؛ يرسل فقط حالة مكان العمل.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('ليس الآن'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('فتح إعدادات الإذن'),
              ),
            ],
          ),
        );
        if (enableBackground == true) {
          _workplaceMonitor.allowBackgroundGeofencing();
          await Geolocator.openAppSettings();
        } else {
          await _workplaceMonitor.clearNativeBackground();
        }
        return;
      }
      final configured = await _workplaceMonitor.hasConfiguredWorkplaces();
      if (!configured || !mounted) return;
      final accepted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
        title: const Text('تحديد موقع العمل'),
        content: const Text('يمكن للتطبيق أثناء استخدامك للوحة الطبيب معرفة دخولك إلى العيادة أو المشفى المسجلين. لا يحفظ مسار تنقلك. هل تريد تفعيل التحقق أثناء استخدام التطبيق؟'),
        actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ليس الآن')), FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('متابعة'))],
      ));
      if (accepted != true) {
        await _workplaceMonitor.clearNativeBackground();
        return;
      }
      if (accepted == true && mounted) {
        await _workplaceMonitor.start();
        if (!mounted) return;
        final enableBackground = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('تفعيل التحقق عند إغلاق التطبيق'),
            content: const Text(
              'يمكن تفعيل اكتشاف دخولك إلى العيادة أو المشفى وخروجك منه حتى عندما لا تكون لوحة الطبيب مفتوحة. يحتاج ذلك إلى اختيار «السماح طوال الوقت» من إعدادات الموقع. لا يُرسل التطبيق مسارك أو إحداثياتك إلى الخادم؛ يرسل فقط حالة مكان العمل.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('ليس الآن'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('فتح إعدادات الإذن'),
              ),
            ],
          ),
        );
        if (enableBackground == true) {
          _workplaceMonitor.allowBackgroundGeofencing();
          await Geolocator.openAppSettings();
        } else {
          await _workplaceMonitor.clearNativeBackground();
        }
      }
    } catch (_) {}
  }
  @override void dispose(){_bookingPoll?.cancel();_workplaceMonitor.dispose();api.close();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('لوحة الطبيب'),actions:[const ThemeModeAction(),IconButton(tooltip:'تجديد الاشتراك',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorRenewalPage())),icon:const Icon(Icons.autorenew)),IconButton(tooltip:'طلبات الحجز الجديدة',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorBookingRequestsPage())),icon:const Icon(Icons.event_note_outlined)),IconButton(tooltip:'الوصفات التي أصدرتها',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorPrescriptionsPage())),icon:const Icon(Icons.receipt_long_outlined)),IconButton(tooltip:'الإحصائيات',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorAnalyticsPage())),icon:const Icon(Icons.analytics_outlined)),IconButton(tooltip:'الإشعارات',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const NotificationsPage())),icon:const Icon(Icons.notifications_none)),IconButton(tooltip:'المحادثات',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationListPage(userId:widget.userId))),icon:const Icon(Icons.chat_bubble_outline)),IconButton(tooltip:'ملف الطبيب',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorProfilePage(onAccountDeleted: _logout))).then((_) {if(mounted){_refresh();_startWorkplaceMonitoring();}}),icon:const Icon(Icons.medical_information_outlined)),IconButton(onPressed:_logout,icon:const Icon(Icons.logout),tooltip:'تسجيل الخروج')]),
    body:FutureBuilder<List<Map<String,dynamic>>>(future:appointments,builder:(context,s){
      if(s.hasError){final error=s.error;final inactive=error is ApiException&&error.statusCode==403;return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Icon(inactive?Icons.hourglass_top:Icons.error_outline,size:42),const SizedBox(height:12),Text(inactive?'حساب الطبيب بانتظار الاعتماد أو تفعيل الاشتراك.':'تعذر تحميل المواعيد.'),if(error is ApiException)Text(error.message,textAlign:TextAlign.center),if(inactive)FilledButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorProfilePage(onAccountDeleted: widget.onLogout))),child:const Text('إكمال ملف الطبيب')),TextButton(onPressed:_refresh,child:const Text('إعادة المحاولة'))])));}
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      final docs=s.data!;final pending=docs.where((d)=>d['status']=='PENDING').length;final confirmed=docs.where((d)=>d['status']=='CONFIRMED').length;
      return RefreshIndicator(onRefresh:()async=>_refresh(),child:ListView(padding:const EdgeInsets.all(16),children:[
        FutureBuilder<Map<String,dynamic>>(future:doctorProfile,builder:(context,p){
          final profile=p.data??<String,dynamic>{};
          final name=(profile['name']??'').toString();
          final specialty=(profile['specialty']??'').toString();
          final city=(profile['city']??'').toString();
          return Card(child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
            DoctorAvatar(photo:profile['photo']?.toString(),name:name,radius:34),
            const SizedBox(width:12),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(name.isEmpty?'أهلاً بك':name,style:Theme.of(context).textTheme.titleMedium),
              if(specialty.isNotEmpty)Text(specialty,style:TextStyle(color:Theme.of(context).colorScheme.primary)),
              if(city.isNotEmpty)Text(city,style:Theme.of(context).textTheme.bodySmall),
            ])),
            IconButton(tooltip:'تعديل الملف',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorProfilePage(onAccountDeleted:widget.onLogout))).then((_) {if(mounted){_refresh();_startWorkplaceMonitoring();}}),icon:const Icon(Icons.edit_outlined)),
          ])));
        }),
        const SizedBox(height:12),
        Text('إدارة مواعيد المرضى',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),
        Row(children:[Expanded(child:_metric('بانتظار الموافقة',pending.toString())),const SizedBox(width:8),Expanded(child:_metric('مؤكدة',confirmed.toString())),const SizedBox(width:8),Expanded(child:_metric('الإجمالي',docs.length.toString()))]),
        const SizedBox(height:12),
        OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const DoctorPatientsPage())),icon:const Icon(Icons.people_outline),label:const Text('قائمة المرضى')),
        const SizedBox(height:8),
        FutureBuilder<Map<String,dynamic>>(future:queue,builder:(context,q){final current=(q.data?['currentNumber'] as num?)?.toInt()??0;final total=(q.data?['lastNumber'] as num?)?.toInt()??0;return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.queue)),title:const Text('طابور اليوم'),subtitle:Text('الدور الحالي: $current من $total'),trailing:FilledButton.tonal(onPressed:q.connectionState==ConnectionState.waiting?null:_advanceQueue,child:const Text('استدعاء التالي'))));}),
        const SizedBox(height:18),if(docs.isEmpty)const Text('لا توجد مواعيد حالياً.'),
        ...docs.map((a){final status=(a['status']??'').toString(),id=(a['id']??'').toString();return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((a['patientName']??'مريض').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
          Text('${a['date']??''} • ${a['time']??''} • الدور ${a['number']??'-'}'),
          if((a['note']??'').toString().isNotEmpty)Text('ملاحظة: ${a['note']}'),Text('الحالة: $status'),const SizedBox(height:8),
          Wrap(spacing:8,children:[
            if(status=='PENDING')FilledButton(onPressed:()=>_change(id,'confirmed'),child:const Text('تأكيد')),
            if(status=='PENDING'||status=='CONFIRMED')OutlinedButton(onPressed:()=>_change(id,'cancelled'),child:const Text('إلغاء')),
            if(status=='CONFIRMED')FilledButton.tonal(onPressed:()=>_change(id,'done'),child:const Text('إنهاء الزيارة')),
            if(status=='CONFIRMED'||status=='DONE')OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorClinicalActionsPage(appointment:a))),icon:const Icon(Icons.medical_information_outlined),label:const Text('وصفة / ملخص')),
            if(status=='CONFIRMED'||status=='DONE')OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorPatientFilesPage(patientId:(a['patientId']??'').toString(),patientName:(a['patientName']??'المريض').toString()))),icon:const Icon(Icons.folder_open_outlined),label:const Text('ملفات المريض')),
            if(status=='DONE'&&a['paidAmount']!=null)Text('المبلغ المسجل: ${a['paidAmount']} ${a['paidCurrency']??''}',style:const TextStyle(color:Colors.green)),
            if(status=='DONE'&&a['paidAmount']==null)OutlinedButton.icon(onPressed:()=>_recordPayment(a),icon:const Icon(Icons.payments_outlined),label:const Text('تسجيل المبلغ المستلم')),
          ])
        ])));})
      ]));
    }));
  static Widget _metric(String label,String value)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(children:[Text(value,style:const TextStyle(fontSize:22,fontWeight:FontWeight.bold)),Text(label,textAlign:TextAlign.center,style:const TextStyle(fontSize:11))])));
}
