import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SehatiApp());
}

class SehatiApp extends StatelessWidget {
  const SehatiApp({super.key});

  static const Color _brand = Color(0xFF087F8C);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'صحتي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F8FA),
        fontFamily: 'Arial',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F8FA),
          foregroundColor: Color(0xFF17313A),
          elevation: 0,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE7EEF1)),
          ),
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: SehatiHomePage(),
      ),
    );
  }
}

class SehatiHomePage extends StatelessWidget {
  const SehatiHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('صحتي', style: TextStyle(fontWeight: FontWeight.w800)),
            Text(
              'طريقك إلى رعاية صحية أقرب',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإشعارات',
            onPressed: () {},
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colorScheme.primary, const Color(0xFF075B68)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.favorite_rounded, color: Colors.white, size: 30),
                SizedBox(height: 16),
                Text(
                  'رعايتك الصحية تبدأ من هنا',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'اكتشف الخدمات الطبية وتابع مواعيدك من مكان واحد.',
                  style: TextStyle(color: Colors.white, height: 1.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'الخدمات الرئيسية',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Color(0xFF17313A),
            ),
          ),
          const SizedBox(height: 12),
          const _ServiceTile(
            icon: Icons.medical_services_outlined,
            title: 'الأطباء والتخصصات',
            subtitle: 'العثور على الطبيب المناسب',
          ),
          const _ServiceTile(
            icon: Icons.calendar_month_outlined,
            title: 'المواعيد والحجوزات',
            subtitle: 'إدارة مواعيدك الطبية',
          ),
          const _ServiceTile(
            icon: Icons.folder_shared_outlined,
            title: 'ملفي الصحي',
            subtitle: 'معلوماتك وسجلاتك الصحية',
          ),
          const _ServiceTile(
            icon: Icons.medication_outlined,
            title: 'الأدوية والوصفات',
            subtitle: 'متابعة أدويتك ووصفاتك',
          ),
          const SizedBox(height: 16),
          const Text(
            'هذه واجهة تأسيسية أولية. الخدمات والحسابات والبيانات غير مربوطة بعد.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF71838A), fontSize: 12, height: 1.5),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            label: 'مواعيدي',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            label: 'الرسائل',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE5F3F4),
          foregroundColor: const Color(0xFF087F8C),
          child: Icon(icon),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_left_rounded),
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('سيتم تفعيل هذه الخدمة ضمن مراحل التطوير.')),
          );
        },
      ),
    );
  }
}
