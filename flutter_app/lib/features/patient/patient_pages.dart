import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/sehati_data.dart';
import '../../data/specialty_catalog.dart';
import 'appointment_booking_page.dart';
import 'communication_pages.dart';
import '../../core/api/api_client.dart';

class DoctorsPage extends StatefulWidget {
 const DoctorsPage({super.key});
 @override State<DoctorsPage> createState()=>_DoctorsPageState();
}
class _DoctorsPageState extends State<DoctorsPage> {
  final search = TextEditingController();
  String specialty = '';
  bool nearbyMode = false;
  bool locating = false;
  Position? currentPosition;

  Future<void> _enableNearby() async {
    setState(() => locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('فعّل خدمة الموقع حتى نعرض الأطباء الأقرب.')),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('إذن الموقع غير متاح. يمكنك استخدام دليل الأطباء بشكل طبيعي.')),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (mounted) {
        setState(() {
          currentPosition = position;
          nearbyMode = true;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديد موقعك حالياً. جرّب مرة ثانية.')),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  double _distanceTo(Map<String, dynamic> doctor) => Geolocator.distanceBetween(
    currentPosition!.latitude,
    currentPosition!.longitude,
    double.parse('${doctor['latitude']}'),
    double.parse('${doctor['longitude']}'),
  );

  @override
  void dispose() { search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final query = _normalizeSpecialtyText(search.text);
    final shown = query.isEmpty ? specialtyCatalog : specialtyCatalog.where((item) =>
      _normalizeSpecialtyText(item.name).contains(query) ||
      item.aliases.any((alias) => _normalizeSpecialtyText(alias).contains(query))
    ).toList();

    return Scaffold(
      backgroundColor: const Color(0xff020817),
      appBar: AppBar(title: const Text('الأطباء والتخصصات'), backgroundColor: const Color(0xff06142a)),
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Color(0xff020817), Color(0xff06142a), Color(0xff020817)],
        )),
        child: SafeArea(
          top: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  const Text('التخصصات الطبية', textAlign: TextAlign.end,
                    style: TextStyle(color: Color(0xfff7faff), fontSize: 22, fontWeight: FontWeight.w900)),
                  Text(query.isEmpty ? 'اكتشف التخصص المناسب لك' : '${shown.length} نتيجة بحث',
                    textAlign: TextAlign.end,
                    style: const TextStyle(color: Color(0xff32c9ff), fontSize: 13, fontWeight: FontWeight.bold)),
                ])),
                Image.asset('assets/specialties/sehati_specialties_hero.jpg',
                  width: 170, height: 112, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox(width: 170, height: 112,
                    child: Icon(Icons.favorite, color: Color(0xff32c9ff), size: 64))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                controller: search, textAlign: TextAlign.right, onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Color(0xfff2f7ff), fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'ابحث عن تخصص طبي...',
                  hintStyle: const TextStyle(color: Color(0xffb7c7dc)),
                  prefixIcon: const Icon(Icons.search, color: Color(0xffb8d9ff)),
                  filled: true, fillColor: const Color(0xff0b1c35),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28),
                    borderSide: const BorderSide(color: Color(0xff246fc0), width: 1.4)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28),
                    borderSide: const BorderSide(color: Color(0xff72dfff), width: 1.6)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
              children: [
                if (shown.isEmpty) const Padding(padding: EdgeInsets.all(18),
                  child: Text('ما لقينا تخصص بهذا الاسم. جرّب كلمة ثانية', textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xffb8c7da)))),
                for (final group in (query.isEmpty ? specialtyGroups : const <String>[]))
                  if (shown.any((item) => item.group == group)) ...[
                    _SpecialtyGroupHeading(title: group),
                    _SpecialtyRows(items: shown.where((item) => item.group == group).toList(),
                      selected: specialty, onPick: (name) => setState(() => specialty = specialty == name ? '' : name)),
                  ],
                if (query.isNotEmpty && shown.isNotEmpty)
                  _SpecialtyRows(items: shown, selected: specialty,
                    onPick: (name) => setState(() => specialty = specialty == name ? '' : name)),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: OutlinedButton.icon(
                      onPressed: locating
                          ? null
                          : (nearbyMode
                              ? () => setState(() {
                                    nearbyMode = false;
                                    currentPosition = null;
                                  })
                              : _enableNearby),
                      icon: locating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(nearbyMode ? Icons.clear : Icons.near_me),
                      label: Text(
                        locating
                            ? 'جارٍ تحديد موقعك...'
                            : nearbyMode
                                ? 'إلغاء ترتيب الأقرب'
                                : 'الأطباء الأقرب إليّ',
                      ),
                    ),
                  ),
                ),
                Padding(padding: const EdgeInsets.only(top: 18, bottom: 8),
                  child: Row(children: [
                    const Expanded(child: Divider(color: Color(0xff304779))),
                    const SizedBox(width: 10),
                    const Text('الأطباء', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 10),
                    const Expanded(child: Divider(color: Color(0xff304779))),
                  ])),
                if (specialty.isNotEmpty) Align(alignment: Alignment.centerRight,
                  child: TextButton(onPressed: () => setState(() => specialty = ''),
                    child: const Text('إلغاء اختيار التخصص'))),
                StreamBuilder(
                  stream: SehatiData.doctors(query: search.text, specialty: specialty),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) return const Padding(padding: EdgeInsets.all(20),
                      child: Center(child: Text('تعذر تحميل الدليل.')));
                    if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(20),
                      child: Center(child: CircularProgressIndicator()));
                    if (snapshot.data!.isEmpty) return const Padding(padding: EdgeInsets.all(20),
                      child: Center(child: Text('لا توجد نتائج.')));
                    final doctors = List<Map<String, dynamic>>.from(snapshot.data!);
                    if (nearbyMode && currentPosition != null) {
                      doctors.removeWhere((doctor) =>
                          double.tryParse('${doctor['latitude'] ?? ''}') == null ||
                          double.tryParse('${doctor['longitude'] ?? ''}') == null);
                      doctors.sort((a, b) => _distanceTo(a).compareTo(_distanceTo(b)));
                    }
                    if (nearbyMode && doctors.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(
                          child: Text('لا توجد عيادات لديها موقع جغرافي مسجل حالياً.'),
                        ),
                      );
                    }
                    return Column(
                      children: doctors.map<Widget>((doctor) {
                        final distance = nearbyMode ? _distanceTo(doctor) : null;
                        final distanceLabel = distance == null
                            ? ''
                            : distance < 1000
                                ? ' • ${distance.round()} م'
                                : ' • ${(distance / 1000).toStringAsFixed(1)} كم';
                        return Card(
                          color: const Color(0xff101d3c),
                          child: ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: Color(0xff183d66),
                              child: Icon(Icons.medical_services, color: Color(0xff7cebff)),
                            ),
                            title: Text(doctor['name'] ?? 'طبيب'),
                            subtitle: Text(
                              '${doctor['specialty'] ?? ''} • ${doctor['city'] ?? ''}$distanceLabel',
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DoctorDetailPage(doctor: doctor),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            )),
          ]),
        ),
      ),
    );
  }
}

String _normalizeSpecialtyText(String value) => value.trim().toLowerCase()
  .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
  .replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll(' ', '');

class _SpecialtyGroupHeading extends StatelessWidget {
  const _SpecialtyGroupHeading({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 5),
    child: Row(children: [
      const Expanded(child: DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(
          colors: [Colors.transparent, Color(0xff4a6dff), Color(0xffb44bff)])),
        child: SizedBox(height: 2))),
      const SizedBox(width: 9),
      Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
      const SizedBox(width: 9),
      Container(width: 24, height: 2, decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xff24cfff), Color(0xff8a5cff)]),
        borderRadius: BorderRadius.all(Radius.circular(4)))),
    ]),
  );
}

class _SpecialtyRows extends StatelessWidget {
  const _SpecialtyRows({required this.items, required this.selected, required this.onPick});
  final List<SpecialtyInfo> items;
  final String selected;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var index = 0; index < items.length; index += 3) {
      final rowItems = items.skip(index).take(3).toList();
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final item in rowItems) ...[
            Expanded(child: _SpecialtyTile(item: item, selected: selected == item.name,
              onTap: () => onPick(item.name))),
            if (item != rowItems.last) const SizedBox(width: 8),
          ],
          for (var empty = rowItems.length; empty < 3; empty++) ...[
            const SizedBox(width: 8), const Expanded(child: SizedBox()),
          ],
        ]),
      ));
    }
    return Column(children: rows);
  }
}

class _SpecialtyTile extends StatelessWidget {
  const _SpecialtyTile({required this.item, required this.selected, required this.onTap});
  final SpecialtyInfo item;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final accent = selected ? const Color(0xff66e8ff) : const Color(0xff267eff);
    return InkWell(
      onTap: onTap, borderRadius: BorderRadius.circular(20),
      child: Column(children: [
        AspectRatio(aspectRatio: 1.32, child: Container(
          padding: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            gradient: const SweepGradient(colors: [Color(0xff66e8ff), Color(0xff267eff), Color(0xffb45dff), Color(0xff66e8ff)]),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [BoxShadow(color: accent.withValues(alpha: selected ? .34 : .18), blurRadius: 11, spreadRadius: 1)],
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                colors: [Color(0xff102b4a), Color(0xff061329), Color(0xff101a3b)]),
              borderRadius: BorderRadius.circular(18.5)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const RadialGradient(colors: [Color(0x7742bfff), Color(0x332d4d91), Color(0x00152d58)]),
                borderRadius: BorderRadius.circular(17)),
              child: Center(child: Image.asset('assets/specialties/sp_${item.image}.png',
                width: 88, height: 88, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(_specialtyFallbackIcon(item.image), size: 42, color: const Color(0xff7cebff)))),
            ),
          ),
        )),
        Transform.translate(offset: const Offset(0, -1), child: Container(
          width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff07172d), Color(0xff15385e), Color(0xff07172d)]),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(17), top: Radius.circular(9)),
            border: Border.all(color: const Color(0xff70cfff))),
          child: Text(item.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xfff7faff), fontSize: 11, height: 1.18, fontWeight: FontWeight.w900)),
        )),
      ]),
    );
  }
}

IconData _specialtyFallbackIcon(String image) {
  switch (image) {
    case 'eye': case 'eye_surgery': return Icons.visibility;
    case 'heart': case 'heart_surgery': case 'vessels': case 'pregnant': case 'fertility':
    case 'uterus': case 'geriatrics': case 'palliative': case 'pediatric_cardiology':
    case 'maternal_fetal': return Icons.favorite;
    case 'child': case 'newborn': case 'child_surgery': case 'tooth_kid': return Icons.child_care;
    case 'brain': case 'psych': case 'brain_surgery': case 'pediatric_neurology':
    case 'child_psych': return Icons.psychology;
    case 'knee': case 'bone_surgery': case 'spine': case 'rheum': case 'hand_surgery':
    case 'jaw': case 'braces': case 'implant': case 'gums': case 'rootcanal':
    case 'bariatric': case 'scalpel': case 'pain': case 'breast_surgery':
    case 'vascular_surgery': return Icons.healing;
    case 'ent': case 'hearing': case 'larynx': return Icons.hearing;
    case 'skin': case 'hair': case 'plastic': return Icons.face;
    case 'lungs': case 'lung_surgery': return Icons.air;
    case 'nutrition': case 'intestines': case 'stomach_surgery': case 'colorectal': return Icons.restaurant;
    case 'physio': case 'sport': case 'rehab': return Icons.directions_run;
    case 'ambulance': return Icons.local_hospital;
    case 'xray': case 'lab': case 'tumor': case 'tumor_surgery': case 'public_health':
    case 'forensic': case 'interventional_radiology': case 'nuclear_medicine':
    case 'pathology': case 'clinical_pathology': case 'radiation_oncology': return Icons.science;
    case 'thyroid': case 'blood': case 'virus': case 'allergy': case 'thyroid_surgery':
    case 'genetics': case 'metabolic': case 'transplant': return Icons.biotech;
    case 'kidney': case 'bladder': case 'liver': case 'organs': return Icons.water_drop;
    case 'family': case 'steth': case 'tooth': case 'anesthesia': case 'occupational':
    case 'travel_medicine': return Icons.medical_services;
    case 'sleep': return Icons.access_time;
    default: return Icons.medical_services;
  }
}

class DoctorDetailPage extends StatefulWidget {
 const DoctorDetailPage({super.key,required this.doctor});final Map<String,dynamic> doctor;
 @override State<DoctorDetailPage> createState()=>_DoctorDetailPageState();
}
class _DoctorDetailPageState extends State<DoctorDetailPage>{
 bool favorite=false,busy=false;
 @override void initState(){super.initState();_loadFavorite();}
 Future<void> _loadFavorite()async{try{final list=await SehatiData.favorites();if(mounted)setState(()=>favorite=list.any((d)=>(d['doctorId']??'').toString()==(widget.doctor['uid']??'').toString()));}catch(_){}}
 Future<void> _toggleFavorite()async{if(busy)return;setState(()=>busy=true);try{final id=(widget.doctor['uid']??'').toString();if(favorite){await SehatiData.removeFavorite(id);}else{await SehatiData.addFavorite(id);}if(mounted)setState(()=>favorite=!favorite);}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحديث المفضلة.')));}finally{if(mounted)setState(()=>busy=false);}}
 Future<void> _messageDoctor()async{try{final id=(widget.doctor['uid']??'').toString();final conversation=await SehatiData.createConversation(doctorId:id);final user=await SehatiData.currentUser();if(!mounted)return;await Navigator.push(context,MaterialPageRoute(builder:(_)=>ConversationPage(conversationId:conversation['id'].toString(),userId:(user['id']??'').toString(),title:(widget.doctor['name']??'الطبيب').toString())));}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر بدء المحادثة.')));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text((widget.doctor['name']??'ملف الطبيب').toString()),actions:[IconButton(onPressed:busy?null:_toggleFavorite,icon:Icon(favorite?Icons.favorite:Icons.favorite_border),tooltip:'المفضلة')]),body:ListView(padding:const EdgeInsets.all(16),children:[
  ListTile(title:Text((widget.doctor['name']??'').toString()),subtitle:Text('${widget.doctor['specialty']??''} • ${widget.doctor['city']??''}')),
  if(widget.doctor['clinicName']!=null)ListTile(title:const Text('العيادة'),subtitle:Text(widget.doctor['clinicName'].toString())),
  if(widget.doctor['address']!=null)ListTile(title:const Text('العنوان'),subtitle:Text(widget.doctor['address'].toString())),
  const SizedBox(height:8),
  OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DoctorBranchesViewPage(doctorId:(widget.doctor['uid']??'').toString()))),icon:const Icon(Icons.location_city_outlined),label:const Text('فروع العيادة')),
  const SizedBox(height:16),
  FilledButton.icon(onPressed:_messageDoctor,icon:const Icon(Icons.chat),label:const Text('مراسلة الطبيب')),
  const SizedBox(height:8),
  OutlinedButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AppointmentBookingPage(doctor:widget.doctor))),icon:const Icon(Icons.calendar_month),label:const Text('احجز موعداً')),
 ]));
}
class PatientHealthPage extends StatefulWidget {
 const PatientHealthPage({super.key});
 @override State<PatientHealthPage> createState()=>_PatientHealthPageState();
}
class _PatientHealthPageState extends State<PatientHealthPage> {
 final fields=List.generate(5,(_)=>TextEditingController()); bool loaded=false,busy=false; String msg='';
 static const labels=['فصيلة الدم','الحساسيات','الأمراض والحالات المزمنة','جهة اتصال للطوارئ','ملاحظات'];
 @override void dispose(){for(final f in fields){f.dispose();}super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملفي الصحي')),body:StreamBuilder<Map<String,dynamic>?>(stream:SehatiData.health(),builder:(context,s){
  if(s.hasData&&!loaded){final d=s.data??{};const keys=['bloodType','allergies','conditions','emergencyContact','notes'];for(var i=0;i<5;i++){fields[i].text=d[keys[i]]??'';}loaded=true;}
  return ListView(padding:const EdgeInsets.all(16),children:[
   const Text('بياناتك الصحية خاصة بك. لا تشاركها إلا مع طبيب موثوق.'),
   for(var i=0;i<5;i++)Padding(padding:const EdgeInsets.only(top:12),child:TextField(controller:fields[i],maxLines:[1,3,3,1,3][i],decoration:InputDecoration(labelText:labels[i],border:const OutlineInputBorder()))),
   Text(msg),
   FilledButton(onPressed:busy?null:()async{
    setState(()=>busy=true);
    try{await SehatiData.saveHealth({'bloodType':fields[0].text.trim(),'allergies':fields[1].text.trim(),'conditions':fields[2].text.trim(),'emergencyContact':fields[3].text.trim(),'notes':fields[4].text.trim()});msg='تم الحفظ.';}
    catch(_){msg='فشل الحفظ؛ تحقق من اتصال خادم صحتي.';}
    finally{if(mounted)setState(()=>busy=false);}
   },child:Text(busy?'جارٍ الحفظ':'حفظ الملف الصحي')),
  ]);
 }));
}
class PatientAppointmentsPage extends StatefulWidget {
 const PatientAppointmentsPage({super.key});
 @override State<PatientAppointmentsPage> createState()=>_PatientAppointmentsPageState();
}
class _PatientAppointmentsPageState extends State<PatientAppointmentsPage>{
 late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=SehatiData.patientAppointments().first;}
 void reload()=>setState(()=>future=SehatiData.patientAppointments().first);
 Future<void> showQueue(String id)async{
  try{final q=await SehatiData.queueStatus(id);if(!mounted)return;showDialog<void>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حالة الدور'),content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('رقم دورك: ${q['queueNumber']??'-'}'),Text('الدور الحالي: ${q['currentNumber']??'-'}'),Text('عدد المرضى قبلك: ${q['peopleAhead']??'-'}'),Text('الوقت المتوقع: ${q['time']??'-'}')]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إغلاق'))]));}
  on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر تحميل حالة الدور.')));}
 }
 Future<void> cancel(String id)async{
  final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('إلغاء الموعد؟'),content:const Text('هل تريد إلغاء طلب الموعد؟'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('رجوع')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إلغاء الموعد'))]));
  if(yes!=true)return;
  try{await SehatiData.cancelAppointment(id);if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم إلغاء الموعد.')));reload();}}
  on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر إلغاء الموعد.')));}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('مواعيدي'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل المواعيد.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد مواعيد حالياً.'));
  return RefreshIndicator(onRefresh:()async=>reload(),child:ListView(children:s.data!.map((a){final status=(a['status']??'').toString(),id=(a['id']??'').toString();return Card(child:ListTile(title:Text('${a['date']??''} • ${a['time']??''}'),subtitle:Text('الحالة: $status'),trailing:status=='pending'||status=='confirmed'?Wrap(children:[IconButton(tooltip:'حالة الدور',icon:const Icon(Icons.queue),onPressed:()=>showQueue(id)),IconButton(tooltip:'إلغاء الموعد',icon:const Icon(Icons.event_busy),onPressed:()=>cancel(id))]):null));}).toList()));
 }));
}
class PatientPrescriptionsPage extends StatelessWidget {
 const PatientPrescriptionsPage({super.key});
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('الوصفات الطبية')),body:StreamBuilder<List<Map<String,dynamic>>>(stream:SehatiData.prescriptions(),builder:(context,s){
  if(s.hasError)return const Center(child:Text('تعذر تحميل الوصفات.'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.isEmpty)return const Center(child:Text('لا توجد وصفات محفوظة.'));
  return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((p){
   final items=p['items'] is List?(p['items'] as List):const [];
   return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[const Icon(Icons.receipt_long),const SizedBox(width:8),Expanded(child:Text((p['diagnosis']??'وصفة طبية').toString(),style:const TextStyle(fontWeight:FontWeight.bold)))]),
    if((p['instructions']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(p['instructions'].toString())),
    for(final item in items.whereType<Map>())Padding(padding:const EdgeInsets.only(top:8),child:Text('• ${item['medicine']??''} — ${item['dose']??''} • ${item['frequency']??''} • ${item['duration']??''}')),
    Padding(padding:const EdgeInsets.only(top:8),child:Text((p['createdAt']??'').toString(),style:Theme.of(context).textTheme.bodySmall)),
   ])));
  }).toList());
 }));
}

class PatientProfilePage extends StatefulWidget {
 const PatientProfilePage({super.key});
 @override State<PatientProfilePage> createState()=>_PatientProfilePageState();
}
class _PatientProfilePageState extends State<PatientProfilePage>{
 final api=ApiClient();final birth=TextEditingController(),city=TextEditingController(),address=TextEditingController(),emergency=TextEditingController();
 String name='',email='',gender='';bool loading=true,saving=false;String message='';
 @override void initState(){super.initState();_load();}
 @override void dispose(){for(final c in [birth,city,address,emergency]){c.dispose();}api.close();super.dispose();}
 Future<void> _load()async{try{final r=await api.get('/api/v1/patients/me/profile');final p=r['profile'] as Map<String,dynamic>?;if(p!=null){name=(p['name']??'').toString();email=(p['email']??'').toString();birth.text=(p['birthDate']??'').toString();city.text=(p['city']??'').toString();address.text=(p['address']??'').toString();emergency.text=(p['emergencyPhone']??'').toString();gender=(p['gender']??'').toString();}}on ApiException catch(e){message=e.message;}catch(_){message='تعذر تحميل الملف الشخصي.';}finally{if(mounted)setState(()=>loading=false);}}
 Future<void> _save()async{setState(()=>saving=true);try{await api.put('/api/v1/patients/me/profile',body:{'birthDate':birth.text.trim().isEmpty?null:birth.text.trim(),'gender':gender.isEmpty?null:gender,'city':city.text.trim(),'address':address.text.trim(),'emergencyPhone':emergency.text.trim()});if(mounted)setState(()=>message='تم حفظ بياناتك الشخصية.');}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر حفظ البيانات.');}finally{if(mounted)setState(()=>saving=false);}}
 Widget field(TextEditingController c,String label)=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:c,decoration:InputDecoration(labelText:label)));
 @override Widget build(BuildContext context){if(loading)return const Scaffold(body:Center(child:CircularProgressIndicator()));return Scaffold(appBar:AppBar(title:const Text('بياناتي الشخصية')),body:ListView(padding:const EdgeInsets.all(16),children:[
  ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(name),subtitle:Text(email)),
  field(birth,'تاريخ الميلاد (YYYY-MM-DD)'),
  DropdownButtonFormField<String>(initialValue:const ['male','female'].contains(gender)?gender:null,decoration:const InputDecoration(labelText:'الجنس'),items:const[DropdownMenuItem(value:'male',child:Text('ذكر')),DropdownMenuItem(value:'female',child:Text('أنثى'))],onChanged:(v)=>setState(()=>gender=v??'')),
  const SizedBox(height:10),field(city,'المدينة'),field(address,'العنوان'),field(emergency,'رقم للطوارئ'),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(message)),
  FilledButton(onPressed:saving?null:_save,child:Text(saving?'جارٍ الحفظ...':'حفظ البيانات'))
 ]));}
}

class DoctorBranchesViewPage extends StatefulWidget {
 const DoctorBranchesViewPage({super.key,required this.doctorId});final String doctorId;
 @override State<DoctorBranchesViewPage> createState()=>_DoctorBranchesViewPageState();
}
class _DoctorBranchesViewPageState extends State<DoctorBranchesViewPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<void> _openRoute(Map<String, dynamic> branch) async {
  final latitude = double.tryParse('${branch['latitude'] ?? ''}');
  final longitude = double.tryParse('${branch['longitude'] ?? ''}');
  final address = (branch['address'] ?? '').toString().trim();

  final destination = latitude != null && longitude != null
      ? '$latitude,$longitude'
      : address;
  if (destination.isEmpty) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('موقع هذا الفرع غير متوفر حالياً.')),
    );
    return;
  }

  final uri = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': destination,
  });
  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!opened && mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تعذر فتح تطبيق الخرائط.')),
    );
  }
 }
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/doctors/${widget.doctorId}/branches');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('فروع العيادة')),body:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الفروع.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('لم يضف الطبيب فروعاً إضافية.'));return ListView(children:s.data!.map((b)=>Column(children:[
 ListTile(leading:Icon(b['isPrimary']==true?Icons.star:Icons.location_on_outlined),title:Text((b['name']??b['city']??'فرع').toString()),subtitle:Text('${b['city']??''} • ${b['address']??''}'),trailing:b['phone']==null?null:Text(b['phone'].toString())),
 Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:Align(alignment:Alignment.centerRight,child:OutlinedButton.icon(onPressed:()=>_openRoute(b),icon:const Icon(Icons.directions),label:const Text('عرض الطريق إلى العيادة')))),
 const Divider(),
])).toList());}));
}
