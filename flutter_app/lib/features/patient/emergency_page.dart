import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/sehati_data.dart';
import 'doctor_avatar.dart';

class EmergencyPage extends StatefulWidget {
  const EmergencyPage({super.key});

  @override
  State<EmergencyPage> createState() => _EmergencyPageState();
}

class _EmergencyPageState extends State<EmergencyPage> {
  late Future<List<Map<String, dynamic>>> doctors;

  @override
  void initState() {
    super.initState();
    doctors = SehatiData.emergencyDoctors();
  }

  Future<void> _openMap(String query) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح الخرائط على هذا الجهاز.')),
      );
    }
  }

  Future<void> _openNearestHospital() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('فعّل خدمة الموقع للبحث عن أقرب مستشفى.')),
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
            const SnackBar(content: Text('يلزم السماح بالموقع للعثور على أقرب مستشفى.')),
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
      final query = Uri.encodeComponent('مستشفى طوارئ');
      final uri = Uri.parse(
        'https://www.google.com/maps/search/$query/@'
        '${position.latitude},${position.longitude},14z',
      );
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر فتح الخرائط على هذا الجهاز.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر تحديد موقعك. حاول مجدداً أو افتح الخرائط يدوياً.')),
        );
      }
    }
  }

  Future<void> _call(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (!await launchUrl(uri) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح تطبيق الاتصال.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const danger = Color(0xffff6573);
    return Scaffold(
      appBar: AppBar(title: const Text('الطوارئ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xff32151d),
              border: Border.all(color: danger),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: danger, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'التطبيق ليس بديلاً عن الإسعاف. في الحالات الخطرة اتصل بالإسعاف أو توجّه لأقرب مستشفى فوراً.',
                    style: TextStyle(color: Colors.white, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: danger,
                foregroundColor: Colors.white,
              ),
              onPressed: _openNearestHospital,
              icon: const Icon(Icons.local_hospital_outlined),
              label: const Text('العثور على أقرب مستشفى طوارئ'),
            ),
          ),
          const SizedBox(height: 22),
          const Text(
            'أطباء وعيادات متاحون للطوارئ',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: doctors,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    const Text('تعذر تحميل أطباء الطوارئ. تحقق من اتصالك وحاول مجدداً.'),
                    TextButton.icon(
                      onPressed: () => setState(() => doctors = SehatiData.emergencyDoctors()),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة المحاولة'),
                    ),
                  ],
                );
              }
              final items = snapshot.data ?? const <Map<String, dynamic>>[];
              if (items.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('لا يوجد أطباء مسجلون للطوارئ حالياً. استخدم زر أقرب مستشفى.'),
                );
              }
              return Column(
                children: items.map((doctor) {
                  final name = (doctor['name'] ?? '').toString();
                  final specialty = (doctor['specialty'] ?? '').toString();
                  final clinic = (doctor['clinicName'] ?? '').toString();
                  final city = (doctor['city'] ?? '').toString();
                  final address = (doctor['address'] ?? '').toString();
                  final phone = (doctor['phone'] ?? '').toString().trim();
                  final photo = (doctor['photo'] ?? '').toString();
                  final destination = [clinic, address, city].where((v) => v.trim().isNotEmpty).join('، ');
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              DoctorAvatar(photo: photo, name: name, radius: 27),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                    if (specialty.isNotEmpty)
                                      Text(specialty, style: const TextStyle(color: Color(0xff42d8ff))),
                                    Text([clinic, city].where((v) => v.trim().isNotEmpty).join(' • ')),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (address.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(address, style: const TextStyle(color: Colors.white70)),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (phone.isNotEmpty)
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(backgroundColor: danger),
                                  onPressed: () => _call(phone),
                                  icon: const Icon(Icons.call),
                                  label: const Text('اتصال'),
                                ),
                              OutlinedButton.icon(
                                onPressed: destination.isEmpty
                                    ? null
                                    : () => _openMap(destination),
                                icon: const Icon(Icons.directions),
                                label: const Text('الطريق'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}
