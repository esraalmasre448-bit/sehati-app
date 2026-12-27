import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/sehati_data.dart';
import '../../data/specialty_catalog.dart';
import '../../data/specialty_discovery.dart';
import 'specialty_filter_chips.dart';
import 'appointment_booking_page.dart';
import 'emergency_page.dart';
import 'communication_pages.dart';
import 'doctor_avatar.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_diagnostics_page.dart';
import '../../core/theme/theme_controller.dart';
import '../security/app_lock.dart';
import 'privacy_page.dart';
import '../security/account_deletion_section.dart';
import '../../core/notifications/unifiedpush_settings_card.dart';

class DoctorsPage extends StatefulWidget {
 const DoctorsPage({super.key, this.initialNearby = false, this.initialSpecialty, this.initialQuery = '', this.onLogout});
 final bool initialNearby;
 final String? initialSpecialty;
 final String initialQuery;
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

  @override
  void initState() {
    super.initState();
    specialty = widget.initialSpecialty ?? '';
    search.text = widget.initialQuery;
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBackground = isDark ? const Color(0xff050b20) : const Color(0xfffaf9fd);
    final surface = isDark ? const Color(0xff0b1530) : Colors.white;
    final primaryText = isDark ? const Color(0xfff4f6ff) : const Color(0xff30234b);
    final mutedText = isDark ? const Color(0xffa9b8dc) : const Color(0xff716982);
    final accent = isDark ? const Color(0xff20c9ff) : const Color(0xff6c3fc5);
    final edge = isDark ? const Color(0xff263c78) : const Color(0xffeee8f6);
    final query = normalizeSpecialtyQuery(search.text);
    final shown = discoverSpecialties(
      query: query,
      filter: filter,
      popularOrder: popularOrder,
      nearbyOrder: nearbyOrder,
    );

    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: pageBackground,
        foregroundColor: primaryText,
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('طريق صحتي', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: accent)),
          Text('معاً .. نحو صحة أفضل', style: TextStyle(fontSize: 10, color: mutedText)),
        ]),
        actions: [
          const ThemeModeAction(),
          StreamBuilder<Map<String,dynamic>>(
            stream: SehatiData.notificationEvents(),
            builder: (context, eventSnapshot) => FutureBuilder<List<Map<String,dynamic>>>(
              future: SehatiData.notifications().first,
              builder: (context, snap) {
                final count = snap.data?.where((n) => n['readAt'] == null).length ?? 0;
                return IconButton(
                  tooltip: 'الإشعارات',
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage())),
                  icon: Stack(clipBehavior: Clip.none, children: [
                    Icon(Icons.notifications_none_rounded, color: accent, size: 26),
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
          ),
        ],
      ),
      drawer: Drawer(
        backgroundColor: surface,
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
              colors: [Color(0xff061329), Color(0xff10294a), Color(0xff061329)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Color(0xff246fc0), width: 1.2),
            boxShadow: const [BoxShadow(color: Color(0x3320c9ff), blurRadius: 14, offset: Offset(0,5))],
          ),
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('التخصصات الطبية', textAlign: TextAlign.right,
                style: TextStyle(color: Color(0xfff7faff), fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(query.isEmpty ? 'اكتشف التخصص المناسب لك' : '${shown.length} نتيجة بحث',
                textAlign: TextAlign.right,
                style: const TextStyle(color: Color(0xff32c9ff), fontSize: 13, fontWeight: FontWeight.bold)),
            ])),
            const SizedBox(width: 8),
            Image.asset(
              'assets/specialties_3d/specialties_banner.png',
              width: 142,
              height: 96,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.medical_services_rounded, color: Color(0xffe7d8ff), size: 54),
                Icon(Icons.monitor_heart_rounded, color: Color(0xffffd6f1), size: 34),
              ]),
            ),
          ]),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TextField(
          key: const ValueKey('doctor-directory-search'),
          controller: search, textAlign: TextAlign.right, onChanged: (_) => setState(() {}),
          style: TextStyle(color: primaryText, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'البحث عن التخصص ...',
            hintStyle: TextStyle(color: mutedText),
            prefixIcon: Icon(Icons.search, color: accent),
            filled: true, fillColor: surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide(color: edge)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30),
              borderSide: BorderSide(color: accent, width: 1.5)),
          ),
        )),
        const SizedBox(height: 10),
        SpecialtyFilterChips(
          selected: filter,
          onSelected: _selectFilter,
        ),
        if (filter == 'popular' && !popularLoaded)
          LinearProgressIndicator(minHeight: 2, color: accent),
        Expanded(child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          children: [
            if (filter == 'nearby' && nearbyOrder.isEmpty && !locating)
              Padding(padding: const EdgeInsets.all(14), child: Text('لا توجد عيادات قريبة مسجلة بموقع جغرافي حالياً.',
                textAlign: TextAlign.center, style: TextStyle(color: mutedText))),
            if (filter == 'popular' && popularLoaded && shown.isEmpty)
              Padding(padding: const EdgeInsets.all(14), child: Text('لا توجد طلبات حجز مسجلة بعد.',
                textAlign: TextAlign.center, style: TextStyle(color: mutedText))),
            if (shown.isEmpty && query.isNotEmpty)
              Padding(padding: const EdgeInsets.all(14), child: Text('ما لقينا تخصص بهذا الاسم.',
                textAlign: TextAlign.center, style: TextStyle(color: mutedText))),
            _SpecialtyRows(items: shown, selected: specialty,
              grouped: query.isEmpty && filter == 'all',
              onPick: (name) {
                final chosen = name == 'كلية' ? 'الكلى والمسالك' : name;
                Navigator.push(context, MaterialPageRoute(builder: (_) =>
                  DoctorsPage(initialSpecialty: chosen, onLogout: widget.onLogout)));
              }),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Divider(color: edge)),
              Text(specialty.isEmpty ? 'الأطباء المعتمدون' : 'أطباء تخصص $specialty',
                style: TextStyle(color: accent, fontWeight: FontWeight.w900)),
              const Expanded(child: Divider(color: Color(0xffe1d9ef))),
            ]),
            StreamBuilder(
              stream: SehatiData.doctors(query: search.text, specialty: specialty),
              builder: (context, snapshot) {
                if (snapshot.hasError) return Padding(padding: const EdgeInsets.all(18),
                  child: Center(child: Text('تعذر تحميل دليل الأطباء.', style: TextStyle(color: mutedText))));
                if (!snapshot.hasData) return Padding(padding: const EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator(color: accent)));
                final doctors = List<Map<String,dynamic>>.from(snapshot.data!);
                if (nearbyMode && currentPosition != null) {
                  doctors.removeWhere((d) => double.tryParse('${d['latitude'] ?? ''}') == null ||
                    double.tryParse('${d['longitude'] ?? ''}') == null);
                  doctors.sort((a,b) => _distanceTo(a).compareTo(_distanceTo(b)));
                }
                if (doctors.isEmpty) return Padding(padding: const EdgeInsets.all(18),
                  child: Center(child: Text('لا توجد نتائج مطابقة حالياً.', style: TextStyle(color: mutedText))));
                return Column(children: doctors.map<Widget>((doctor) {
                  final distance = nearbyMode && currentPosition != null ? _distanceTo(doctor) : null;
                  final label = distance == null ? '' : distance < 1000
                    ? ' • ${distance.round()} م' : ' • ${(distance / 1000).toStringAsFixed(1)} كم';
                  return Card(
                    color: surface, elevation: 1, shadowColor: accent.withOpacity(isDark ? .18 : .14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: edge)),
                    child: ListTile(
                      leading: DoctorAvatar(photo: doctor['photo']?.toString(), name: (doctor['name'] ?? '').toString(), radius: 27, backgroundColor: isDark ? const Color(0xff20265b) : const Color(0xfff0e9fb), iconColor: accent),
                      title: Text((doctor['name'] ?? 'طبيب').toString(),
                        style: TextStyle(color: primaryText, fontWeight: FontWeight.bold)),
                      subtitle: Text('${doctor['specialty'] ?? ''} • ${doctor['city'] ?? ''}$label',
                        style: TextStyle(color: mutedText)),
                      trailing: Icon(Icons.chevron_left, color: accent),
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

  void _selectFilter(String value) {
    if (value == 'nearby' && !nearbyMode) {
      _enableNearby();
      return;
    }
    setState(() {
      filter = value;
      if (value == 'all') {
        nearbyMode = false;
        currentPosition = null;
      }
      if (value == 'children' || value == 'popular') {
        nearbyMode = false;
      }
    });
  }
}

class _SpecialtyRows extends StatelessWidget {
  const _SpecialtyRows({
    required this.items,
    required this.selected,
    required this.grouped,
    required this.onPick,
  });

  final List<SpecialtyInfo> items;
  final String selected;
  final bool grouped;
  final ValueChanged<String> onPick;

  Widget _grid(List<SpecialtyInfo> rows) => GridView.count(
    crossAxisCount: 3,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    crossAxisSpacing: 8,
    mainAxisSpacing: 8,
    childAspectRatio: .90,
    children: rows.map((item) => _SpecialtyTile(
      item: item,
      selected: selected == item.name ||
          (selected == 'الكلى والمسالك' && item.name == 'كلية'),
      onTap: () => onPick(item.name),
    )).toList(),
  );

  @override
  Widget build(BuildContext context) {
    if (!grouped) return _grid(items);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: specialtyGroups.map((group) {
        final groupItems = items.where((item) => item.group == group).toList();
        if (groupItems.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 7),
              child: Row(
                children: [
                  Expanded(child: Container(
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Color(0x004A6DFF), Color(0xff4a6dff), Color(0xffb44bff),
                      ]),
                    ),
                  )),
                  const SizedBox(width: 9),
                  Flexible(
                    child: Text(
                      group,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.visible,
                      style: const TextStyle(
                        color: Color(0xfff4f6ff),
                        fontSize: 14,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Container(
                    width: 24,
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xff24cfff), Color(0xff8a5cff)]),
                    ),
                  ),
                ],
              ),
            ),
            _grid(groupItems),
          ],
        );
      }).toList(),
    );
  }
}

class _SpecialtyTile extends StatelessWidget {
  const _SpecialtyTile({required this.item, required this.selected, required this.onTap});
  final SpecialtyInfo item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff20c9ff) : const Color(0xff6c3fc5);
    final textColor = isDark ? const Color(0xfff4f6ff) : const Color(0xff403650);
    final borderColor = isDark ? const Color(0xff246fc0) : const Color(0xffeee8f6);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff102b4a), Color(0xff061329), Color(0xff101a3b)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: selected ? const Color(0xff66e8ff) : borderColor, width: selected ? 1.8 : 1.2),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33168eff), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            colors: [const Color(0x5542bfff), const Color(0x002d4d91)],
                          ),
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ),
                    ),
                    Center(
                      child: Image.asset(
                        _specialtyArtworkAsset(item),
                        width: 76,
                        height: 76,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Icon(
                          _specialtyFallbackIcon(item.image),
                          size: 38,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 34),
              margin: const EdgeInsets.only(top: 2),
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff07172d), Color(0xff15385e), Color(0xff07172d)],
                ),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16), top: Radius.circular(8)),
                border: Border.all(color: selected ? const Color(0xff70cfff) : borderColor),
              ),
              child: Text(
                specialtyDisplayName(item),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? const Color(0xff32c9ff) : textColor,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _specialtyArtworkAsset(SpecialtyInfo item) {
  const featuredAssets = <String, String>{
    'صدرية': 'chest',
    'قلبية': 'heart',
    'أعصاب': 'neurology',
    'عظمية ومفاصل': 'orthopedics',
    'جلدية': 'dermatology',
    'جهاز هضمي': 'digestive',
    'كلية': 'kidney_urinary',
    'طب الأطفال': 'pediatrics',
    'نسائية وتوليد': 'obgyn',
    'أورام': 'oncology',
    'غدد صماء وسكري': 'endocrinology',
    'باطنية': 'internal_medicine',
  };
  final artwork = featuredAssets[item.name];
  if (artwork != null) return 'assets/specialties_3d/$artwork.png';
  return 'assets/specialties/sp_${item.image}.png';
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
  ListTile(leading:DoctorAvatar(photo:widget.doctor['photo']?.toString(),name:(widget.doctor['name']??'').toString(),radius:32),title:Text((widget.doctor['name']??'').toString()),subtitle:Text('${widget.doctor['specialty']??''} • ${widget.doctor['city']??''}')),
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
 const PatientProfilePage({super.key, required this.onAccountDeleted, required this.userId});
 final Future<void> Function() onAccountDeleted;
 final String userId;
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
  const UnifiedPushSettingsCard(),
  Card(child: ListTile(leading: const Icon(Icons.network_check), title: const Text('تشخيص اتصال الخادم'), subtitle: const Text('عرض عنوان API وفحص /healthz'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApiDiagnosticsPage())))),
  AccountDeletionSection(onDeleted: widget.onAccountDeleted),
  Card(child: ListTile(leading: const Icon(Icons.privacy_tip_outlined), title: const Text('سياسة الخصوصية'), subtitle: const Text('البيانات واستخدامها وحقوقك'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PrivacyPage(userId: widget.userId))))),
  field(birth,'تاريخ الميلاد (YYYY-MM-DD)'),
  DropdownButtonFormField<String>(initialValue:const ['male','female'].contains(gender)?gender:null,decoration:const InputDecoration(labelText:'الجنس'),items:const[DropdownMenuItem(value:'male',child:Text('ذكر')),DropdownMenuItem(value:'female',child:Text('أنثى'))],onChanged:(v)=>setState(()=>gender=v??'')),
  const SizedBox(height:10),field(city,'المدينة'),field(address,'العنوان'),field(emergency,'رقم للطوارئ'),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:10),child:Text(message)),
  FilledButton(onPressed:saving?null:_save,child:Text(saving?'جارٍ الحفظ...':'حفظ البيانات'))
 ]));}
}


typedef PatientClinicDoctorsLoader = Future<List<Map<String, dynamic>>> Function();

class PatientClinicDirectionsPage extends StatefulWidget {
 const PatientClinicDirectionsPage({super.key, this.loadDoctors});
 final PatientClinicDoctorsLoader? loadDoctors;

 @override
 State<PatientClinicDirectionsPage> createState() => _PatientClinicDirectionsPageState();
}

class _PatientClinicDirectionsPageState extends State<PatientClinicDirectionsPage> {
 late Future<List<Map<String, dynamic>>> doctors;

 @override
 void initState() {
  super.initState();
  doctors = (widget.loadDoctors ?? () => SehatiData.doctors().first)();
 }

 @override
 Widget build(BuildContext context) => Scaffold(
  appBar: AppBar(title: const Text('اتجاهات العيادة')),
  body: FutureBuilder<List<Map<String, dynamic>>>(
   future: doctors,
   builder: (context, snapshot) {
    if (snapshot.hasError) return const Center(child: Text('تعذر تحميل الأطباء حالياً.'));
    if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
    if (snapshot.data!.isEmpty) return const Center(child: Text('لا يوجد أطباء متاحون حالياً.'));
    return ListView(
     children: snapshot.data!.map((doctor) {
      final id = (doctor['uid'] ?? '').toString();
      final name = (doctor['name'] ?? 'طبيب').toString();
      final subtitle = [doctor['clinicName'], doctor['city'], doctor['address']]
       .where((value) => value != null && value.toString().trim().isNotEmpty)
       .join(' • ');
      return Card(
       child: ListTile(
        leading: DoctorAvatar(photo: doctor['photo']?.toString(), name: name, radius: 26),
        title: Text(name),
        subtitle: Text(subtitle.isEmpty ? 'اختر لعرض فروع العيادة' : subtitle),
        trailing: const Icon(Icons.chevron_left),
        onTap: id.isEmpty ? null : () => Navigator.push(context, MaterialPageRoute(
         builder: (_) => DoctorBranchesViewPage(doctorId: id),
        )),
       ),
      );
     }).toList(),
    );
   },
  ),
 );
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
