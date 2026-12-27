import 'package:flutter/material.dart';

import 'emergency_page.dart';
import 'family_medication_page.dart';
import 'medical_files_page.dart';
import 'patient_pages.dart';
import 'visit_preparation_page.dart';
import 'visit_summary_page.dart';
import 'communication_pages.dart';

/// Central patient hub. Every item navigates to an existing, implemented page.
class PatientServicesPage extends StatelessWidget {
  const PatientServicesPage({super.key, required this.userId});

  final String userId;

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final groups = <_ServiceGroup>[
      _ServiceGroup('الحجز والرعاية', Icons.event_available, [
        _ServiceItem('ابحث عن طبيب', 'حسب التخصص والمدينة', Icons.search,
            () => _open(context, const DoctorsPage())),
        _ServiceItem('مواعيدي والدور', 'الحجوزات ومتابعة حالة الموعد', Icons.calendar_month,
            () => _open(context, const PatientAppointmentsPage())),
        _ServiceItem('الوصول إلى العيادة', 'اختر الطبيب ثم الفرع لعرض الطريق', Icons.directions,
            () => _open(context, const PatientClinicDirectionsPage())),
      ]),
      _ServiceGroup('ملفي الصحي', Icons.health_and_safety, [
        _ServiceItem('ملفي الصحي', 'معلوماتك الصحية الأساسية', Icons.favorite,
            () => _open(context, const PatientHealthPage())),
        _ServiceItem('الوصفات الطبية', 'راجع وصفاتك المسجلة', Icons.receipt_long,
            () => _open(context, const PatientPrescriptionsPage())),
        _ServiceItem('العائلة والأدوية', 'أفراد العائلة وخطط الأدوية', Icons.family_restroom,
            () => _open(context, FamilyAndMedicationPage(userId: userId))),
        _ServiceItem('ملفاتي الطبية', 'التقارير والتحاليل والملفات', Icons.folder_copy,
            () => _open(context, const MedicalFilesPage())),
        _ServiceItem('الاستعداد للزيارة', 'قائمة التجهيز قبل الموعد', Icons.checklist,
            () => _open(context, VisitPreparationPage(userId: userId))),
        _ServiceItem('ملخص الزيارة', 'جهّز الأعراض والأدوية والأسئلة', Icons.assignment,
            () => _open(context, VisitSummaryPage(userId: userId))),
      ]),
      _ServiceGroup('التواصل والخدمات', Icons.support_agent, [
        _ServiceItem('أطبائي المفضلون', 'قائمة الأطباء المحفوظين', Icons.favorite_border,
            () => _open(context, const FavoritesPage())),
        _ServiceItem('المحادثات الطبية', 'تواصل مع الأطباء', Icons.chat,
            () => _open(context, ConversationListPage(userId: userId))),
        _ServiceItem('الطوارئ', 'أطباء الطوارئ وأقرب مستشفى', Icons.emergency,
            () => _open(context, const EmergencyPage()), danger: true),
      ]),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('مركز الخدمات الصحية')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'كل خدماتك الطبية مرتبة في مكان واحد',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 18),
          for (final group in groups) ...[
            Row(
              children: [
                Icon(group.icon, color: Theme.of(context).colorScheme.secondary),
                const SizedBox(width: 8),
                Text(group.title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in group.items)
              Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: item.danger
                        ? const Color(0xff5b1722)
                        : Theme.of(context).colorScheme.secondary.withOpacity(0.14),
                    child: Icon(item.icon,
                        color: item.danger
                            ? const Color(0xffff7b83)
                            : Theme.of(context).colorScheme.secondary),
                  ),
                  title: Text(item.title,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: item.danger ? const Color(0xffff7b83) : null,
                      )),
                  subtitle: Text(item.subtitle),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: item.onTap,
                ),
              ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

class _ServiceGroup {
  const _ServiceGroup(this.title, this.icon, this.items);
  final String title;
  final IconData icon;
  final List<_ServiceItem> items;
}

class _ServiceItem {
  const _ServiceItem(this.title, this.subtitle, this.icon, this.onTap,
      {this.danger = false});
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
}
