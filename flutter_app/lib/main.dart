import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/theme/theme_controller.dart';
import 'core/branding/brand_identity.dart';
import 'core/notifications/notification_session_host.dart';
import 'core/notifications/unifiedpush_notification_service.dart';
import 'features/security/app_lock.dart';
import 'features/onboarding/first_run_guide.dart';
import 'core/api/api_client.dart';
import 'data/auth_repository.dart';
import 'features/auth/auth_page.dart';
import 'features/patient/patient_pages.dart';
import 'data/sehati_data.dart';
import 'data/specialty_catalog.dart';
import 'features/patient/family_medication_page.dart';
import 'features/doctor/doctor_dashboard_page.dart';
import 'features/patient/communication_pages.dart';
import 'features/admin/admin_dashboard_page.dart';
import 'features/patient/medical_files_page.dart';
import 'features/patient/visit_preparation_page.dart';
import 'features/patient/visit_summary_page.dart';
import 'features/patient/emergency_page.dart';
import 'features/patient/patient_services_page.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await UnifiedPushNotificationService.initialize();
  } catch (_) {
    // Foreground SSE remains available if the optional background receiver fails.
  }
  if (args.contains('--unifiedpush-bg')) return;
  await AppThemeController.instance.load();
  runApp(const SehatiApp());
}

class SehatiApp extends StatelessWidget {
  const SehatiApp({super.key});

  @override
  Widget build(BuildContext context) {
    const midnight = Color(0xff050b20);
    const panel = Color(0xff0b1530);
    const cyan = Color(0xff20c9ff);
    const violet = Color(0xffa43cff);
    const edge = Color(0xff263c78);
    final scheme = ColorScheme.fromSeed(
      seedColor: cyan,
      brightness: Brightness.dark,
      surface: panel,
    ).copyWith(
      primary: cyan,
      secondary: violet,
      tertiary: const Color(0xffd35cff),
      surface: panel,
      onSurface: const Color(0xfff4f6ff),
      outline: edge,
    );
    final darkTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: midnight,
      canvasColor: midnight,
      fontFamily: 'Arial',
      appBarTheme: const AppBarTheme(
        backgroundColor: midnight,
        foregroundColor: Color(0xfff4f6ff),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: edge),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: edge),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: cyan, width: 1.6),
        ),
        filled: true,
        fillColor: const Color(0xff091229),
        labelStyle: const TextStyle(color: Color(0xffb7c8f2)),
        prefixIconColor: cyan,
      ),
      cardTheme: CardThemeData(
        color: panel,
        surfaceTintColor: Colors.transparent,
        elevation: 5,
        shadowColor: const Color(0x882c6fff),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: edge, width: 1.1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xff080f27),
        indicatorColor: Color(0xff263c78),
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(color: Color(0xffe9edff), fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: panel,
        selectedColor: const Color(0xff20265b),
        side: const BorderSide(color: edge),
        labelStyle: const TextStyle(color: Color(0xfff4f6ff)),
        secondaryLabelStyle: const TextStyle(color: cyan),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xff173e91),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
    final lightTheme = ThemeData.light(useMaterial3: true);
    return AnimatedBuilder(
      animation: AppThemeController.instance,
      builder: (context, _) => MaterialApp(
      title: BrandIdentity.appName, debugShowCheckedModeBanner: false,
      locale: const Locale('ar'), supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: AppThemeController.instance.mode,
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: BrandedSplash(child: ApiAuthGate()),
      ),
      ),
    );
  }
}

class ApiAuthGate extends StatefulWidget {
  const ApiAuthGate({super.key});
  @override
  State<ApiAuthGate> createState() => _ApiAuthGateState();
}

class _ApiAuthGateState extends State<ApiAuthGate> {
  late final ApiClient api;
  late final AuthRepository auth;
  late Future<Map<String, dynamic>?> session;

  @override
  void initState() {
    super.initState();
    api = ApiClient();
    auth = AuthRepository(api);
    session = _loadSession();
  }

  Future<Map<String, dynamic>?> _loadSession() async {
    if (await api.readAccessToken() == null) return null;
    try {
      final user = await auth.currentUser();
      unawaited(UnifiedPushNotificationService.resumeForAuthenticatedSession());
      return user;
    } on ApiException catch (e) {
      if (e.statusCode == 401) await api.clearSession();
      return null;
    } catch (_) {
      return null;
    }
  }

  void _refresh() => setState(() => session = _loadSession());

  Future<void> _logout() async {
    await UnifiedPushNotificationService.unregister();
    await auth.logout();
    _refresh();
  }

  @override
  void dispose() { api.close(); super.dispose(); }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: session,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final user = snapshot.data;
      if (user == null) return _LoginWithRefresh(onLogin: _refresh);
      final role = (user['accountType'] ?? user['role'] ?? 'patient').toString();
      final userId = (user['id'] ?? '').toString();
      late final Widget dashboard;
      if (role == 'admin') {
        dashboard = AdminDashboardPage(onLogout: _logout);
      } else if (role == 'doctor' || role == 'clinic') {
        dashboard = DoctorDashboardPage(userId: userId, onLogout: _logout);
      } else {
        dashboard = SehatiHomePage(user: user, onLogout: _logout);
      }
      return AppLockGate(
        onMaxAttempts: _logout,
        child: FirstRunGuideGate(
          key: ValueKey('first-run-guide-$userId'),
          userId: userId,
          accountType: role,
          child: NotificationSessionHost(
            key: ValueKey('notification-session-$userId'),
            userId: userId,
            child: dashboard,
          ),
        ),
      );
    },
  );
}

class _LoginWithRefresh extends StatefulWidget {
  const _LoginWithRefresh({required this.onLogin});
  final VoidCallback onLogin;
  @override
  State<_LoginWithRefresh> createState() => _LoginWithRefreshState();
}
class _LoginWithRefreshState extends State<_LoginWithRefresh> {
  @override
  Widget build(BuildContext context) => AuthPage(onAuthenticated: widget.onLogin);
}

class SehatiHomePage extends StatefulWidget {
  const SehatiHomePage({super.key, required this.user, required this.onLogout});
  final Map<String, dynamic> user;
  final Future<void> Function() onLogout;
  @override
  State<SehatiHomePage> createState() => _SehatiHomePageState();
}

class _SehatiHomePageState extends State<SehatiHomePage> {
  int index = 0;
  bool _elderlyMode = false;

  @override
  void initState() {
    super.initState();
    _loadElderlyMode();
  }

  Future<void> _loadElderlyMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _elderlyMode = prefs.getBool('elderly_mode') ?? false);
  }

  Future<void> _setElderlyMode(bool enabled) async {
    setState(() => _elderlyMode = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('elderly_mode', enabled);
  }
  static const titles = ['التخصصات الطبية', 'الأطباء القريبين', 'الرئيسية', 'مواعيدي', 'حسابي'];
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pages = [
      DoctorsPage(onLogout: widget.onLogout),
      DoctorsPage(initialNearby: true, onLogout: widget.onLogout),
      _Dashboard(user: widget.user, onSelect: (v) => setState(() => index = v), elderlyMode: _elderlyMode, onElderlyModeChanged: _setElderlyMode, onLogout: widget.onLogout),
      const PatientAppointmentsPage(),
      PatientProfilePage(onAccountDeleted: widget.onLogout),
    ];
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(
          MediaQuery.textScalerOf(context).scale(1.0) * (_elderlyMode ? 1.2 : 1.0),
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(visualDensity: _elderlyMode ? VisualDensity.comfortable : VisualDensity.standard),
        child: Scaffold(
      appBar: index < 2 ? null : AppBar(
        title: Text(titles[index], style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          const ThemeModeAction(),
          IconButton(tooltip: 'الإشعارات', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage())), icon: const Icon(Icons.notifications_none)),
          IconButton(tooltip: 'تسجيل الخروج', onPressed: widget.onLogout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: pages[index],
      floatingActionButton: FloatingActionButton(
        onPressed: () => setState(() => index = 2),
        backgroundColor: isDark ? const Color(0xff20c9ff) : const Color(0xff6c3fc5),
        foregroundColor: isDark ? const Color(0xff050b20) : Colors.white,
        elevation: 5,
        shape: const CircleBorder(),
        tooltip: 'الرئيسية',
        child: const Icon(Icons.home_rounded, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: isDark ? const Color(0xff080f27) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        child: SizedBox(height: 66, child: Row(children: [
          _navButton(0, Icons.grid_view_rounded, 'التخصصات'),
          _navButton(1, Icons.near_me_outlined, 'الأطباء القريبين'),
          const SizedBox(width: 72),
          _navButton(3, Icons.calendar_month_outlined, 'مواعيدي'),
          _navButton(4, Icons.person_outline_rounded, 'حسابي'),
        ])),
      ),
        ),
      ),
    );
  }
  Widget _navButton(int target, IconData icon, String label) {
    final active = index == target;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? const Color(0xff20c9ff) : const Color(0xff6c3fc5);
    final inactiveColor = isDark ? const Color(0xff8b9cc8) : const Color(0xff91899f);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => index = target),
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 62,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: active ? activeColor : inactiveColor),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                softWrap: true,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  height: 1.0,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active ? activeColor : inactiveColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.user, required this.onSelect, required this.elderlyMode, required this.onElderlyModeChanged, required this.onLogout});
  final Map<String, dynamic> user;
  final ValueChanged<int> onSelect;
  final bool elderlyMode;
  final ValueChanged<bool> onElderlyModeChanged;
  final Future<void> Function() onLogout;
  @override
  Widget build(BuildContext context) {
    final displayName = (user['name'] ?? user['fullName'] ?? '').toString();
    return ListView(padding: const EdgeInsets.all(18), children: [
      Card(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          const Icon(Icons.accessibility_new),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('وضع كبار السن', style: TextStyle(fontWeight: FontWeight.bold)),
            Text(elderlyMode ? 'الخطوط والعناصر مكبّرة' : 'تكبير الخطوط وتسهيل اللمس'),
          ])),
          Switch(value: elderlyMode, onChanged: onElderlyModeChanged),
        ]),
      )),
      Container(padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff087fd1), Color(0xff6524b8), Color(0xff170d43)]),
          borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.favorite, color: Color(0xff42d8ff), size: 32), const SizedBox(height: 14),
          Text('أهلاً $displayName', style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
          const Text('رعايتك الصحية تبدأ من هنا', style: TextStyle(color: Colors.white))])),
      const SizedBox(height: 12),
      Card(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: TextField(
          key: const ValueKey('patient-home-search'),
          textAlign: TextAlign.right,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'ابحث عن طبيب أو عيادة أو تخصص...',
            prefixIcon: Icon(Icons.search),
            border: InputBorder.none,
          ),
          onSubmitted: (value) => _openDoctorSearch(context, value),
        ),
      )),
      const SizedBox(height: 20), const Text('الخدمات الصحية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      Card(child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.grid_view_rounded)),
        title: const Text('مركز الخدمات الصحية', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('كل خدماتك الطبية في مكان واحد'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => PatientServicesPage(userId: (user['id'] ?? '').toString()),
        )),
      )),
      const SizedBox(height: 10),
      Card(child: ListTile(
        leading: const CircleAvatar(backgroundColor: Color(0xff5b1722), child: Icon(Icons.emergency, color: Color(0xffff6b75))),
        title: const Text('الطوارئ', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xffff7b83))),
        subtitle: const Text('أطباء الطوارئ وأقرب مستشفى'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmergencyPage())),
      )),
      const SizedBox(height: 22),
      _featuredSpecialties(context),
      const SizedBox(height: 18),
      _featuredDoctors(context),
      const SizedBox(height: 18),
      _tile(context, Icons.medical_services, 'الأطباء والتخصصات', 'ابحث عن طبيب معتمد', 0),
      _tile(context, Icons.calendar_month, 'المواعيد', 'تابع مواعيدك الطبية', 3),
      Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.health_and_safety)), title: const Text('الملف الصحي'), subtitle: const Text('أدر معلوماتك الصحية'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientHealthPage())))),
      Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.receipt_long)), title: const Text('الوصفات الطبية'), subtitle: const Text('راجع وصفاتك'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PatientPrescriptionsPage())))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.checklist, color: Color(0xff42d8ff))),
        title: const Text('الاستعداد للزيارة', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('قائمة تجهيزاتك قبل موعد الطبيب'), trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VisitPreparationPage(userId: (user['id'] ?? '').toString()))))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.family_restroom, color: Color(0xffb56bff))),
        title: const Text('العائلة والأدوية', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('إدارة أفراد العائلة وخطط الأدوية'), trailing: const Icon(Icons.chevron_left),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyAndMedicationPage())))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.person_outline, color: Color(0xff42d8ff))), title: const Text('بياناتي الشخصية'), subtitle: const Text('تعديل بيانات التواصل والعنوان'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientProfilePage(onAccountDeleted: onLogout))))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.folder_copy_outlined, color: Color(0xff42d8ff))), title: const Text('ملفاتي الطبية'), subtitle: const Text('حفظ التقارير والتحاليل والوصفات'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MedicalFilesPage())))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.chat_bubble_outline, color: Color(0xffb56bff))), title: const Text('المحادثات الطبية'), subtitle: const Text('تواصل مع الأطباء'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ConversationListPage(userId: (user['id'] ?? '').toString()))))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.favorite_border, color: Color(0xffb56bff))), title: const Text('أطبائي المفضلون'), subtitle: const Text('قائمة الأطباء المحفوظين'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesPage())))),
      Card(child: ListTile(leading: const CircleAvatar(backgroundColor: Color(0xff20265b), child: Icon(Icons.assignment_outlined, color: Color(0xff42d8ff))), title: const Text('ملخص قبل زيارة الطبيب'), subtitle: const Text('جهّز الأعراض والأدوية والأسئلة'), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => VisitSummaryPage(userId: (user['id'] ?? '').toString()))))),
      const SizedBox(height: 12),
      const Text('يمكنك متابعة المحادثات والإشعارات من حسابك.', style: TextStyle(color: Colors.blueGrey, fontSize: 12, height: 1.5))]);
  }
  void _openDoctorSearch(BuildContext context, String value) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => DoctorsPage(initialQuery: value.trim(), onLogout: onLogout),
    ));
  }

  Widget _featuredSpecialties(BuildContext context) {
    const names = [
      'طب العيون', 'عظمية ومفاصل', 'قلبية', 'طب الأسنان',
      'أعصاب', 'طب الأطفال', 'نسائية وتوليد', 'جلدية',
    ];
    final items = specialtyCatalog.where((item) => names.contains(item.name)).toList()
      ..sort((a, b) => names.indexOf(a.name).compareTo(names.indexOf(b.name)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('التخصصات الطبية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text('اختر التخصص الذي تبحث عنه', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
      const SizedBox(height: 10),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 2.25,
        ),
        itemBuilder: (context, index) {
          final item = items[index];
          final icon = switch (item.image) {
            'eye' => Icons.visibility_outlined,
            'bone' || 'bones' => Icons.accessibility_new,
            'heart' => Icons.favorite_border,
            'tooth' => Icons.medical_services_outlined,
            'brain' => Icons.psychology_outlined,
            'child' => Icons.child_care_outlined,
            'pregnant' => Icons.pregnant_woman,
            'skin' => Icons.face_retouching_natural,
            _ => Icons.medical_information_outlined,
          };
          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => DoctorsPage(initialSpecialty: item.name, onLogout: onLogout),
              )),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  minLeadingWidth: 32,
                  leading: CircleAvatar(radius: 16, child: Icon(icon, size: 18)),
                  title: Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_left, size: 18),
                ),
              ),
            ),
          );
        },
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => DoctorsPage(onLogout: onLogout),
          )),
          icon: const Icon(Icons.grid_view_rounded, size: 18),
          label: const Text('كل التخصصات'),
        ),
      ),
    ]);
  }

  Widget _featuredDoctors(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton(onPressed: () => onSelect(0), child: const Text('عرض الكل')),
          const Text('أطباء وعيادات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        ],
      ),
      SizedBox(
        height: 174,
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: SehatiData.doctors(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('تعذر تحميل الأطباء حالياً.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final doctors = snapshot.data!;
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
                          const CircleAvatar(radius: 27, child: Icon(Icons.person_outline, size: 30)),
                          const SizedBox(height: 8),
                          Text(name.isEmpty ? 'طبيب' : name, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 3),
                          Text(specialty, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12)),
                          if (city.isNotEmpty) Text(city, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.blueGrey, fontSize: 11)),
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

  Widget _tile(BuildContext context, IconData icon, String title, String subtitle, int target) =>
    Card(child: ListTile(leading: CircleAvatar(child: Icon(icon)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_left), onTap: () => onSelect(target)));
}
