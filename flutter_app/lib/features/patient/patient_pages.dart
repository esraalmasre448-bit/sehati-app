import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/sehati_data.dart';
import '../../data/specialty_catalog.dart';
import 'appointment_booking_page.dart';
import 'emergency_page.dart';
import 'communication_pages.dart';
import '../../core/api/api_client.dart';
import '../security/app_lock.dart';
import 'privacy_page.dart';
import '../security/account_deletion_section.dart';

class DoctorsPage extends StatefulWidget {
 const DoctorsPage({super.key, this.initialNearby = false, this.onLogout});
 final bool initialNearby;
 final Future<void> Function()? onLogout;
 @override State<DoctorsPage> createState()=>_DoctorsPageState();
}
class _DoctorsPageState extends State<DoctorsPage> {
  final search = TextEditingController();
  String specialty = '';
  String filter = 'all';
  final ApiClient api = ApiClient();
  List<String> popularOrder = [];
  List<String> nearbyOrder = [];
  bool popularLoaded = false;
  bool nearbyMode = false;
  bool locating = false;
  Position? currentPosition;

  static const featuredOrder = <String>[
    'صدرية','قلبية','أعصاب','عظمية ومفاصل','جلدية','جهاز هضمي','كلية',
    'طب الأطفال','نسائية وتوليد','أورام','غدد صماء وسكري','باطنية',
  ];

  @override
  void initState() {
    super.initState();
    _loadPopular();
    if (widget.initialNearby) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _enableNearby());
    }
  }

  Future<void> _loadPopular() async {
    try {
      final result = await api.get('/api/v1/specialties/popular');
      final rows = result['items'];
      if (rows is List) {
        final counts = <String,int>{};
        for (final row in rows.whereType<Map>()) {
          final name = (row['name'] ?? '').toString();
          if (name.isNotEmpty) counts[name] = (row['requests'] as num?)?.toInt() ?? 0;
        }
        final combinedKidney = (counts['كلية'] ?? 0) + (counts['مسالك بولية'] ?? 0);
        if (combinedKidney > 0) counts['كلية'] = combinedKidney;
        final sorted = counts.entries.where((e) => e.value > 0 && e.key != 'مسالك بولية').toList()
          ..sort((a,b) => b.value.compareTo(a.value));
        if (mounted) setState(() {
          popularOrder = sorted.map((e) => e.key).toList();
          popularLoaded = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => popularLoaded = true);
    }
  }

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
      final doctors = await SehatiData.doctors().first;
      final distances = <String,double>{};
      for (final doctor in doctors) {
        final name = (doctor['specialty'] ?? '').toString();
        final lat = double.tryParse('${doctor['latitude'] ?? ''}');
        final lon = double.tryParse('${doctor['longitude'] ?? ''}');
        if (name.isEmpty || lat == null || lon == null) continue;
        final distance = Geolocator.distanceBetween(position.latitude, position.longitude, lat, lon);
        if (!distances.containsKey(name) || distance < distances[name]!) distances[name] = distance;
      }
      if (distances.containsKey('مسالك بولية')) {
        final urinary = distances['مسالك بولية']!;
        final kidney = distances['كلية'];
        if (kidney == null || urinary < kidney) distances['كلية'] = urinary;
        distances.remove('مسالك بولية');
      }
      final ordered = distances.keys.toList()..sort((a,b) => distances[a]!.compareTo(distances[b]!));
      if (mounted) {
        setState(() {
          currentPosition = position;
          nearbyMode = true;
          nearbyOrder = ordered;
          filter = 'nearby';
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
  void dispose() { search.dispose(); api.close(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final query = _normalizeSpecialtyText(search.text);
    var shown = specialtyCatalog.where((item) =>
      query.isEmpty || _normalizeSpecialtyText(item.name).contains(query) ||
      item.aliases.any((alias) => _normalizeSpecialtyText(alias).contains(query))
    ).toList();

    if (filter == 'popular') {
      shown = shown.where((e) => popularOrder.contains(e.name)).toList()
        ..sort((a,b) => popularOrder.indexOf(a.name).compareTo(popularOrder.indexOf(b.name)));
    } else if (filter == 'nearby') {
      shown = shown.where((e) => nearbyOrder.contains(e.name)).toList()
        ..sort((a,b) => nearbyOrder.indexOf(a.name).compareTo(nearbyOrder.indexOf(b.name)));
    } else if (filter == 'children') {
      shown = shown.where((e) => e.name.contains('أطفال') || e.name.contains('حديثي الولادة') || e.name.contains('الأم والجنين') ||
        e.aliases.any((a) => a.contains('أطفال') || a.contains('اطفال') || a.contains('حديثي الولادة'))).toList();
    } else {
      shown.sort((a,b) {
        final ai = featuredOrder.indexOf(a.name), bi = featuredOrder.indexOf(b.name);
        final av = ai < 0 ? 999 : ai, bv = bi < 0 ? 999 : bi;
        return av.compareTo(bv);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xfffaf9fd),
      appBar: AppBar(
        backgroundColor: const Color(0xfffaf9fd),
        foregroundColor: const Color(0xff33205e),
        elevation: 0,
        title: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('طريق صحتي', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Color(0xff4f2c91))),
          Text('معاً .. نحو صحة أفضل', style: TextStyle(fontSize: 10, color: Color(0xff77718a))),
        ]),
        actions: [
          FutureBuilder<List<Map<String,dynamic>>>(
            future: SehatiData.notifications().first,
            builder: (context, snap) {
              final count = snap.data?.where((n) => n['readAt'] == null).length ?? 0;
              return IconButton(
                tooltip: 'الإشعارات',
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage())),
                icon: Stack(clipBehavior: Clip.none, children: [
                  const Icon(Icons.notifications_none_rounded, color: Color(0xff6c3fc5), size: 26),
                  if (count > 0) Positioned(right: -7, top: -6, child: Container(
                    constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: const BoxDecoration(color: Color(0xffe53955), shape: BoxShape.circle),
                    child: Text(count > 99 ? '99+' : '$count', textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                  )),
                ]),
              );
            },
          ),
          Builder(builder: (ctx) => IconButton(
            tooltip: 'القائمة',
            onPressed: () => Scaffold.of(ctx).openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: Color(0xff6c3fc5)),
          )),
        ],
      ),
      drawer: Drawer(
        backgroundColor: Colors.white,
        child: ListView(padding: EdgeInsets.zero, children: [
          const DrawerHeader(decoration: BoxDecoration(gradient: LinearGradient(
            colors: [Color(0xff6c3fc5), Color(0xff3b6fe0)])),
            child: Align(alignment: Alignment.bottomRight, child: Text('طريق صحتي\nمعاً .. نحو صحة أفضل',
              textAlign: TextAlign.right, style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)))),
          ListTile(leading: const Icon(Icons.favorite_border), title: const Text('أطبائي المفضلون'),
            onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesPage())); }),
          ListTile(leading: const Icon(Icons.emergency_outlined), title: const Text('الطوارئ'),
            onTap: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyPage())); }),
          if (widget.onLogout != null) ListTile(leading: const Icon(Icons.logout), title: const Text('تسجيل الخروج'), onTap: () async { Navigator.pop(context); await widget.onLogout!(); }),
        ]),
      ),
      body: SafeArea(child: Column(children: [
        Container(
          margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft,
              colors: [Color(0xff6c3fc5), Color(0xff3b6fe0)]),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [BoxShadow(color: Color(0x226c3fc5), blurRadius: 14, offset: Offset(0,5))],
          ),
          child: Row(children: [
            const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('التخصصات الطبية', textAlign: TextAlign.right,
                style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900)),
              SizedBox(height: 4),
              Text('اختر التخصص الذي تحتاجه', textAlign: TextAlign.right,
                style: TextStyle(color: Color(0xfff0eaff), fontSize: 13)),
            ])),
            const SizedBox(width: 8),
            const Icon(Icons.medical_services_rounded, color: Color(0xffe7d8ff), size: 54),
            const Icon(Icons.monitor_heart_rounded, color: Color(0xffffd6f1), size: 34),
          ]),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TextField(
          controller: search, textAlign: TextAlign.right, onChanged: (_) => setState(() {}),
          style: const TextStyle(color: Color(0xff30234b), fontSize: 14),
          decoration: InputDecoration(
            hintText: 'البحث عن التخصص ...',
            hintStyle: const TextStyle(color: Color(0xff928aa2)),
            prefixIcon: const Icon(Icons.search, color: Color(0xff6c3fc5)),
            filled: true, fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(color: Color(0xffe5def1))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30),
              borderSide: const BorderSide(color: Color(0xff6c3fc5), width: 1.5)),
          ),
        )),
        const SizedBox(height: 10),
        SizedBox(height: 42, child: ListView(
          scrollDirection: Axis.horizontal, reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            _filterChip('جميع التخصصات', 'all'),
            _filterChip('الأكثر طلباً', 'popular'),
            _filterChip('الأقرب إليك', 'nearby'),
            _filterChip('الأطفال', 'children'),
          ],
        )),
        if (filter == 'popular' && !popularLoaded)
          const LinearProgressIndicator(minHeight: 2, color: Color(0xff6c3fc5)),
        Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          children: [
            if (filter == 'nearby' && nearbyOrder.isEmpty && !locating)
              const Padding(padding: EdgeInsets.all(14), child: Text('لا توجد عيادات قريبة مسجلة بموقع جغرافي حالياً.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xff716982)))),
            if (filter == 'popular' && popularLoaded && shown.isEmpty)
              const Padding(padding: EdgeInsets.all(14), child: Text('لا توجد طلبات حجز مسجلة بعد.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xff716982)))),
            if (shown.isEmpty && query.isNotEmpty)
              const Padding(padding: EdgeInsets.all(14), child: Text('ما لقينا تخصص بهذا الاسم.',
                textAlign: TextAlign.center, style: TextStyle(color: Color(0xff716982)))),
            _SpecialtyRows(items: shown, selected: specialty,
              onPick: (name) { final chosen = name == 'كلية' ? 'الكلى والمسالك' : name; setState(() => specialty = specialty == chosen ? '' : chosen); }),
            const SizedBox(height: 12),
            Row(children: [
              const Expanded(child: Divider(color: Color(0xffe1d9ef))),
              Text(specialty.isEmpty ? 'الأطباء المعتمدون' : 'أطباء تخصص $specialty',
                style: const TextStyle(color: Color(0xff4f2c91), fontWeight: FontWeight.w900)),
              const Expanded(child: Divider(color: Color(0xffe1d9ef))),
            ]),
            StreamBuilder(
              stream: SehatiData.doctors(query: search.text, specialty: specialty),
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Padding(padding: EdgeInsets.all(18),
                  child: Center(child: Text('تعذر تحميل دليل الأطباء.', style: TextStyle(color: Color(0xff716982)))));
                if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator(color: Color(0xff6c3fc5))));
                final doctors = List<Map<String,dynamic>>.from(snapshot.data!);
                if (nearbyMode && currentPosition != null) {
                  doctors.removeWhere((d) => double.tryParse('${d['latitude'] ?? ''}') == null ||
                    double.tryParse('${d['longitude'] ?? ''}') == null);
                  doctors.sort((a,b) => _distanceTo(a).compareTo(_distanceTo(b)));
                }
                if (doctors.isEmpty) return const Padding(padding: EdgeInsets.all(18),
                  child: Center(child: Text('لا توجد نتائج مطابقة حالياً.', style: TextStyle(color: Color(0xff716982)))));
                return Column(children: doctors.map<Widget>((doctor) {
                  final distance = nearbyMode && currentPosition != null ? _distanceTo(doctor) : null;
                  final label = distance == null ? '' : distance < 1000
                    ? ' • ${distance.round()} م' : ' • ${(distance / 1000).toStringAsFixed(1)} كم';
                  return Card(
                    color: Colors.white, elevation: 1, shadowColor: const Color(0x226c3fc5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
                      side: const BorderSide(color: Color(0xffeee8f6))),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: Color(0xfff0e9fb),
                        child: Icon(Icons.medical_services_outlined, color: Color(0xff6c3fc5))),
                      title: Text((doctor['name'] ?? 'طبيب').toString(),
                        style: const TextStyle(color: Color(0xff30234b), fontWeight: FontWeight.bold)),
                      subtitle: Text('${doctor['specialty'] ?? ''} • ${doctor['city'] ?? ''}$label',
                        style: const TextStyle(color: Color(0xff716982))),
                      trailing: const Icon(Icons.chevron_left, color: Color(0xff6c3fc5)),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => DoctorDetailPage(doctor: doctor))),
                    ),
                  );
                }).toList());
              },
            ),
          ],
        )),
      ])),
    );
  }

  Widget _filterChip(String label, String value) {
    final selected = filter == value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          if (value == 'nearby' && !nearbyMode) { _enableNearby(); return; }
          setState(() {
            filter = value;
            if (value == 'all') { nearbyMode = false; currentPosition = null; }
            if (value == 'children' || value == 'popular') { nearbyMode = false; }
          });
        },
        selectedColor: const Color(0xff6c3fc5),
        backgroundColor: Colors.white,
        labelStyle: TextStyle(color: selected ? Colors.white : const Color(0xff5d5270),
          fontWeight: FontWeight.w700, fontSize: 12),
        side: BorderSide(color: selected ? const Color(0xff6c3fc5) : const Color(0xffe5def1)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        showCheckmark: false,
      ),
    );
  }
}

String _normalizeSpecialtyText(String value) => value.toLowerCase()
  .replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا')
  .replaceAll('ة', 'ه').replaceAll('ى', 'ي')
  .replaceAll(RegExp(r'[\s\u064B-\u065F\u0670]'), '');

class _SpecialtyRows extends StatelessWidget {
  const _SpecialtyRows({required this.items, required this.selected, required this.onPick});
  final List<SpecialtyInfo> items;
  final String selected;
  final ValueChanged<String> onPick;
  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisSpacing: 7,
    mainAxisSpacing: 8,
    childAspectRatio: 1.48,
    children: items.map((item) => _SpecialtyTile(
      item: item, selected: selected == item.name || (selected == 'الكلى والمسالك' && item.name == 'كلية'), onTap: () => onPick(item.name),
    )).toList(),
  );
}

class _SpecialtyTile extends StatelessWidget {
  const _SpecialtyTile({required this.item, required this.selected, required this.onTap});
  final SpecialtyInfo item;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    elevation: selected ? 3 : 1,
    shadowColor: const Color(0x226c3fc5),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? const Color(0xff6c3fc5) : const Color(0xffeee8f6), width: selected ? 1.5 : 1),
        ),
        child: Row(children: [
          Image.asset('assets/specialties/sp_${item.image}.png',
            width: 31, height: 34, fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(_specialtyFallbackIcon(item.image), size: 25, color: const Color(0xff6c3fc5))),
          const SizedBox(width: 3),
          Expanded(child: Text(item.name == 'كلية' ? 'الكلى والمسالك' : item.name, textAlign: TextAlign.center, maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: selected ? const Color(0xff6c3fc5) : const Color(0xff403650),
              fontSize: 10, height: 1.15, fontWeight: FontWeight.w800))),
          Container(
            width: 17, height: 17,
            decoration: const BoxDecoration(color: Color(0xff6c3fc5), shape: BoxShape.circle),
            child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 13),
          ),
        ]),
      ),
    ),
  );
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
 final fields=List.generate(5,(_)=>TextEditingController());
 final ApiClient api=ApiClient();
 late Future<List<Map<String,dynamic>>> sharing;
 bool loaded=false,busy=false,sharingBusy=false; String msg='';
 static const labels=['فصيلة الدم','الحساسيات','الأمراض والحالات المزمنة','جهة اتصال للطوارئ','ملاحظات'];
 @override void initState(){super.initState();sharing=_loadSharing();}
 @override void dispose(){for(final f in fields){f.dispose();}api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _loadSharing()async{
  final r=await api.get('/api/v1/health-profile/shares');
  final v=r['items'];
  return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];
 }
 void _refreshSharing()=>setState(()=>sharing=_loadSharing());
 Future<void> _toggleSharing(Map<String,dynamic> item)async{
  if(sharingBusy)return;
  final id=(item['doctorId']??'').toString(),active=item['shared']==true;
  setState(()=>sharingBusy=true);
  try{
   if(active){await api.delete('/api/v1/health-profile/share/$id');}
   else{await api.post('/api/v1/health-profile/share/$id');}
   if(mounted){setState(()=>msg=active?'تم إلغاء مشاركة الملف الصحي.':'تمت مشاركة الملف الصحي لمدة 30 يوماً.');_refreshSharing();}
  }on ApiException catch(e){if(mounted)setState(()=>msg=e.message);}
  catch(_){if(mounted)setState(()=>msg='تعذر تحديث صلاحية مشاركة الملف.');}
  finally{if(mounted)setState(()=>sharingBusy=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملفي الصحي')),body:StreamBuilder<Map<String,dynamic>?>(stream:SehatiData.health(),builder:(context,s){
  if(s.hasData&&!loaded){final d=s.data??{};const keys=['bloodType','allergies','conditions','emergencyContact','notes'];for(var i=0;i<5;i++){fields[i].text=d[keys[i]]??'';}loaded=true;}
  return ListView(padding:const EdgeInsets.all(16),children:[
   const Text('بياناتك الصحية خاصة بك. لا تشاركها إلا مع طبيب موثوق.'),
   for(var i=0;i<5;i++)Padding(padding:const EdgeInsets.only(top:12),child:TextField(controller:fields[i],maxLines:[1,3,3,1,3][i],decoration:InputDecoration(labelText:labels[i],border:const OutlineInputBorder()))),
   Text(msg),
   FilledButton(onPressed:busy?null:()async{
    setState(()=>busy=true);
    try{await SehatiData.saveHealth({'bloodType':fields[0].text.trim(),'allergies':fields[1].text.trim(),'conditions':fields[2].text.trim(),'emergencyContact':fields[3].text.trim(),'notes':fields[4].text.trim()});if(mounted)setState(()=>msg='تم الحفظ.');}
    catch(_){if(mounted)setState(()=>msg='فشل الحفظ؛ تحقق من اتصال خادم صحتي.');}
    finally{if(mounted)setState(()=>busy=false);}
   },child:Text(busy?'جارٍ الحفظ':'حفظ الملف الصحي')),
   const Divider(height:32),
   const Text('مشاركة الملف الصحي بموافقتك',style:TextStyle(fontWeight:FontWeight.bold)),
   const Text('تظهر هنا فقط الأطباء الذين لديك معهم موعد مؤكد أو مكتمل. تنتهي المشاركة بعد 30 يوماً ويمكنك إلغاؤها بأي وقت.'),
   FutureBuilder<List<Map<String,dynamic>>>(future:sharing,builder:(context,s){
    if(s.hasError)return const Text('تعذر تحميل صلاحيات المشاركة.');
    if(!s.hasData)return const Padding(padding:EdgeInsets.all(12),child:Center(child:CircularProgressIndicator()));
    if(s.data!.isEmpty)return const Text('لا يوجد طبيب مؤهل للمشاركة حالياً.');
    return Column(children:s.data!.map((item){
     final active=item['shared']==true;
     return Card(child:ListTile(
      title:Text((item['name']??'طبيب').toString()),
      subtitle:Text('${item['specialty']??''}${active&&item['expiresAt']!=null?' • تنتهي: ${item['expiresAt']}':''}'),
      trailing:OutlinedButton(onPressed:sharingBusy?null:()=>_toggleSharing(item),child:Text(active?'إلغاء المشاركة':'مشاركة 30 يوماً')),
     ));
    }).toList());
   }),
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
class PatientPrescriptionsPage extends StatefulWidget {
 const PatientPrescriptionsPage({super.key});
 @override State<PatientPrescriptionsPage> createState()=>_PatientPrescriptionsPageState();
}
class _PatientPrescriptionsPageState extends State<PatientPrescriptionsPage> {
 final ApiClient api=ApiClient();
 bool deleting=false;
 @override void dispose(){api.close();super.dispose();}
 Future<void> _hide(String id) async {
  final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
   title:const Text('إخفاء الوصفة؟'),
   content:const Text('ستختفي من ملفك فقط، وستبقى ظاهرة للطبيب.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),
    FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إخفاء'))],
  ));
  if(ok!=true||deleting)return;
  setState(()=>deleting=true);
  try{
   await api.delete('/api/v1/prescriptions/$id');
   if(mounted){setState((){});ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم إخفاء الوصفة من ملفك فقط.')));}
  }on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}
  catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر إخفاء الوصفة.')));}
  finally{if(mounted)setState(()=>deleting=false);}
 }
 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:const Text('الوصفات الطبية')),
  body:StreamBuilder<List<Map<String,dynamic>>>(stream:SehatiData.prescriptions(),builder:(context,s){
   if(s.hasError)return const Center(child:Text('تعذر تحميل الوصفات.'));
   if(!s.hasData)return const Center(child:CircularProgressIndicator());
   if(s.data!.isEmpty)return const Center(child:Text('لا توجد وصفات محفوظة.'));
   return ListView(padding:const EdgeInsets.all(12),children:s.data!.map((p){
    final id=(p['id']??'').toString();
    final items=p['items'] is List?(p['items'] as List):const [];
    return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Row(children:[const Icon(Icons.receipt_long),const SizedBox(width:8),Expanded(child:Text(
       (p['kind']??'rx')=='lab'?'طلب تحاليل':'وصفة دوائية',
       style:const TextStyle(fontWeight:FontWeight.bold))),
      IconButton(tooltip:'إخفاء من ملفي فقط',onPressed:deleting?null:()=>_hide(id),icon:const Icon(Icons.visibility_off_outlined))]),
     if((p['diagnosis']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(p['diagnosis'].toString())),
     if((p['documentText']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(p['documentText'].toString())),
     if((p['instructions']??'').toString().isNotEmpty)Padding(padding:const EdgeInsets.only(top:6),child:Text(p['instructions'].toString())),
     for(final item in items.whereType<Map>())Padding(padding:const EdgeInsets.only(top:8),child:Text('• ${item['medicine']??''} — ${item['dose']??''} • ${item['frequency']??''} • ${item['duration']??''}')),
     Padding(padding:const EdgeInsets.only(top:8),child:Text((p['createdAt']??'').toString(),style:Theme.of(context).textTheme.bodySmall)),
    ])));
   }).toList());
  }),
 );
}

class PatientProfilePage extends StatefulWidget {
 const PatientProfilePage({super.key, required this.onAccountDeleted});
 final Future<void> Function() onAccountDeleted;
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
  const AppLockSettingsSection(),
  AccountDeletionSection(onDeleted: widget.onAccountDeleted),
  Card(child: ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('سياسة الخصوصية'), subtitle: const Text('البيانات واستخدامها وحقوقك'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPage())))),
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
