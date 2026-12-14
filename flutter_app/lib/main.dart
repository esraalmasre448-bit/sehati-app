import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'features/auth/auth_page.dart';
import 'features/patient/patient_pages.dart';
import 'features/patient/family_medication_page.dart';
import 'features/doctor/doctor_dashboard_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? error;
  try {
    await Firebase.initializeApp();
  } catch (e) {
    error = e;
  }
  runApp(SehatiApp(firebaseReady: error == null, firebaseError: error));
}

class SehatiApp extends StatelessWidget {
  const SehatiApp({super.key, required this.firebaseReady, this.firebaseError});

  final bool firebaseReady;
  final Object? firebaseError;

  @override
  Widget build(BuildContext context) {
    final theme = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff087f8c)),
      scaffoldBackgroundColor: const Color(0xfff5f8fa),
      fontFamily: 'Arial',
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xffe7eef1)),
        ),
      ),
    );

    return MaterialApp(
      title: 'صحتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: theme,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: firebaseReady
            ? const AuthGate()
            : FirebaseSetupPage(error: firebaseError),
      ),
    );
  }
}

class FirebaseSetupPage extends StatelessWidget {
  const FirebaseSetupPage({super.key, this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 54),
              const SizedBox(height: 12),
              const Text(
                'إعداد Firebase غير مكتمل',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Text(
                'يلزم تسجيل تطبيقي Android وiOS في مشروع sehati-92e5e وإضافة ملفات إعداد المنصتين قبل تفعيل الحسابات.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                error?.toString() ?? '',
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) return const AuthPage();
        return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: FirebaseFirestore.instance.collection('users').doc(user.uid).get(),
          builder: (context, profile) {
            if (profile.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (profile.hasError || !profile.hasData || !profile.data!.exists) {
              return Scaffold(
                body: Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('تعذر تحميل ملف الحساب.'),
                    const SizedBox(height: 8),
                    FilledButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('تسجيل الخروج')),
                  ]),
                )),
              );
            }
            final role = profile.data!.data()?['accountType'];
            if (role == 'doctor' || role == 'clinic') {
              return DoctorAccessGate(uid: user.uid);
            }
            return const SehatiHomePage();
          },
        );
      },
    );
  }
}

/// A doctor/clinic account must be approved and have an active subscription
/// before the Flutter dashboard is exposed. Firestore rules remain the
/// authoritative enforcement layer; this gate is a matching UI safeguard.
class DoctorAccessGate extends StatelessWidget {
  const DoctorAccessGate({super.key, required this.uid});

  final String uid;

  Future<bool> _hasAccess() async {
    final db = FirebaseFirestore.instance;
    final doctor = await db.collection('doctors').doc(uid).get();
    if (!doctor.exists || doctor.data()?['approved'] != true) return false;

    final subscription = await db.collection('subscriptions').doc(uid).get();
    final data = subscription.data();
    final expiresAt = data?['expiresAt'];
    if (data?['status'] != 'ACTIVE' || expiresAt is! Timestamp) return false;
    return expiresAt.toDate().isAfter(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _hasAccess(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const _DoctorAccessNotice(
            message: 'تعذر التحقق من اعتماد الحساب والاشتراك. حاول مجدداً أو تواصل مع الدعم.',
          );
        }
        if (snapshot.data != true) {
          return const _DoctorAccessNotice(
            message: 'حساب الطبيب أو العيادة بانتظار الاعتماد أو يحتاج إلى اشتراك فعال. لن تُفتح لوحة الإدارة قبل استيفاء الشروط.',
          );
        }
        return const DoctorDashboardPage();
      },
    );
  }
}

class _DoctorAccessNotice extends StatelessWidget {
  const _DoctorAccessNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('حالة حساب الطبيب')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified_user_outlined, size: 52),
              const SizedBox(height: 16),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('تسجيل الخروج'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SehatiHomePage extends StatefulWidget {
  const SehatiHomePage({super.key});

  @override
  State<SehatiHomePage> createState() => _SehatiHomePageState();
}

class _SehatiHomePageState extends State<SehatiHomePage> {
  int index = 0;

  static const titles = [
    'الرئيسية',
    'مواعيدي',
    'ملفي الصحي',
    'الأطباء',
    'الوصفات',
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      _Dashboard(onSelect: (value) => setState(() => index = value)),
      const PatientAppointmentsPage(),
      const PatientHealthPage(),
      const DoctorsPage(),
      const PatientPrescriptionsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[index], style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'مواعيدي'),
          NavigationDestination(icon: Icon(Icons.health_and_safety_outlined), label: 'ملفي الصحي'),
          NavigationDestination(icon: Icon(Icons.medical_services_outlined), label: 'الأطباء'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'الوصفات'),
        ],
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.onSelect});

  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff087f8c), Color(0xff075b68)],
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.favorite, color: Colors.white, size: 32),
              const SizedBox(height: 14),
              Text(
                'أهلاً ${user?.displayName ?? ''}',
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const Text('رعايتك الصحية تبدأ من هنا', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('الخدمات الصحية', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        _tile(context, Icons.medical_services, 'الأطباء والتخصصات', 'ابحث عن طبيب معتمد', 3),
        _tile(context, Icons.calendar_month, 'المواعيد', 'تابع مواعيدك الطبية', 1),
        _tile(context, Icons.health_and_safety, 'الملف الصحي', 'أدر معلوماتك الصحية', 2),
        _tile(context, Icons.receipt_long, 'الوصفات الطبية', 'راجع وصفاتك', 4),
        Card(child: ListTile(leading: const CircleAvatar(child: Icon(Icons.family_restroom)), title: const Text('العائلة والأدوية', style: TextStyle(fontWeight: FontWeight.bold)), subtitle: const Text('إدارة أفراد العائلة وخطط الأدوية'), trailing: const Icon(Icons.chevron_left), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyAndMedicationPage())))),
        const SizedBox(height: 12),
        const Text(
          'الحجز والمراسلة والتنبيهات تحتاج استكمال تكامل الخدمات الخلفية وإعدادات المنصات قبل تفعيلها.',
          style: TextStyle(color: Colors.blueGrey, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title, String subtitle, int target) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_left),
        onTap: () => onSelect(target),
      ),
    );
  }
}
