import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/sehati_data.dart';
import 'patient_pages.dart';
import 'doctor_avatar.dart';

typedef PatientHomeDoctorsLoader = Future<List<Map<String, dynamic>>> Function();
typedef PatientHomePositionLoader = Future<Position?> Function();

/// Sorts located doctors by distance and keeps records without coordinates
/// visible at the end, ordered by name. It never fabricates a distance.
List<Map<String, dynamic>> sortPatientHomeDoctorsByDistance(
  List<Map<String, dynamic>> doctors,
  Position? position,
) {
  final sorted = List<Map<String, dynamic>>.of(doctors);
  if (position == null) return sorted;

  double? distance(Map<String, dynamic> doctor) {
    final latitude = double.tryParse('${doctor['latitude'] ?? ''}');
    final longitude = double.tryParse('${doctor['longitude'] ?? ''}');
    if (latitude == null || longitude == null) return null;
    return Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      latitude,
      longitude,
    );
  }

  sorted.sort((a, b) {
    final aDistance = distance(a);
    final bDistance = distance(b);
    if (aDistance == null && bDistance == null) {
      return (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString());
    }
    if (aDistance == null) return 1;
    if (bDistance == null) return -1;
    return aDistance.compareTo(bDistance);
  });
  return sorted;
}

class PatientHomeDoctorsSection extends StatefulWidget {
  const PatientHomeDoctorsSection({
    super.key,
    required this.onViewAll,
    this.loadDoctors,
    this.locatePosition,
  });

  final VoidCallback onViewAll;
  final PatientHomeDoctorsLoader? loadDoctors;
  final PatientHomePositionLoader? locatePosition;

  @override
  State<PatientHomeDoctorsSection> createState() => _PatientHomeDoctorsSectionState();
}

class _PatientHomeDoctorsSectionState extends State<PatientHomeDoctorsSection> {
  late Future<List<Map<String, dynamic>>> _doctors;
  Position? _position;
  bool _locating = false;
  String _locationMessage = '';

  @override
  void initState() {
    super.initState();
    _doctors = (widget.loadDoctors ?? () => SehatiData.doctors().first)();
  }

  Future<Position?> _requestPosition() async {
    if (widget.locatePosition != null) return widget.locatePosition!();

    if (!await Geolocator.isLocationServiceEnabled()) {
      _locationMessage = 'خدمة الموقع متوقفة. يمكنك تصفح الأطباء بدونها.';
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _locationMessage = 'لم يتم منح إذن الموقع؛ بقي ترتيب الأطباء كما هو.';
      return null;
    }

    final lastKnown = await Geolocator.getLastKnownPosition();
    if (lastKnown != null) return lastKnown;

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
  }

  Future<void> _toggleNearby() async {
    if (_position != null) {
      setState(() {
        _position = null;
        _locationMessage = 'تم إلغاء ترتيب القرب.';
      });
      return;
    }
    if (_locating) return;

    setState(() {
      _locating = true;
      _locationMessage = '';
    });
    try {
      final position = await _requestPosition();
      if (!mounted) return;
      setState(() {
        _position = position;
        if (position != null) _locationMessage = 'تم ترتيب الأطباء حسب الأقرب إليك.';
        if (position == null && _locationMessage.isEmpty) {
          _locationMessage = 'تعذر تحديد موقعك حالياً؛ يمكنك متابعة التصفح.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _locationMessage = 'تعذر تحديد موقعك حالياً؛ يمكنك متابعة التصفح.';
        });
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton(onPressed: widget.onViewAll, child: const Text('عرض الكل')),
          const Text('أطباء وعيادات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          key: const ValueKey('patient-home-nearby-button'),
          onPressed: _locating ? null : _toggleNearby,
          icon: _locating
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_position == null ? Icons.near_me_outlined : Icons.sort),
          label: Text(_locating
              ? 'جارٍ تحديد الموقع...'
              : _position == null ? 'رتّب حسب الأقرب إليك' : 'إلغاء ترتيب القرب'),
        ),
      ),
      if (_locationMessage.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(_locationMessage, textAlign: TextAlign.right,
              style: Theme.of(context).textTheme.bodySmall),
        ),
      SizedBox(
        height: 174,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _doctors,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('تعذر تحميل الأطباء حالياً.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final doctors = sortPatientHomeDoctorsByDistance(snapshot.data!, _position);
            if (doctors.isEmpty) {
              return const Center(child: Text('لا يوجد أطباء معتمدون حالياً.'));
            }
            return ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: doctors.length > 12 ? 12 : doctors.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final doctor = doctors[index];
                final name = (doctor['name'] ?? '').toString();
                final specialty = (doctor['specialty'] ?? '').toString();
                final city = (doctor['city'] ?? '').toString();
                final latitude = double.tryParse('${doctor['latitude'] ?? ''}');
                final longitude = double.tryParse('${doctor['longitude'] ?? ''}');
                final distance = _position != null && latitude != null && longitude != null
                    ? Geolocator.distanceBetween(
                        _position!.latitude, _position!.longitude, latitude, longitude)
                    : null;
                final distanceLabel = distance == null
                    ? null
                    : distance < 1000
                        ? '${distance.round()} م'
                        : '${(distance / 1000).toStringAsFixed(1)} كم';
                return SizedBox(
                  width: 158,
                  child: Card(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => DoctorDetailPage(doctor: doctor),
                      )),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          DoctorAvatar(photo: doctor['photo']?.toString(), name: name, radius: 27),
                          const SizedBox(height: 8),
                          Text(name.isEmpty ? 'طبيب' : name, maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: accent, fontSize: 12)),
                          if (city.isNotEmpty) Text(city, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.blueGrey, fontSize: 11)),
                          if (distanceLabel != null)
                            Text(distanceLabel, style: TextStyle(color: accent, fontSize: 11)),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}
