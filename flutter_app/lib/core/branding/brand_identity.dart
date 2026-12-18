import 'package:flutter/material.dart';

class BrandIdentity {
  static const appName = 'Tareeq Sehati';
  static const arabicName = 'طريق صحتي';
  static const developerCredit = 'تم التنفيذ والتطوير بواسطة Sohaib Al-Turkmani';
  static const midnight = Color(0xff050b20);
  static const cyan = Color(0xff20c9ff);
  static const violet = Color(0xffa43cff);
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 88});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            colors: [BrandIdentity.cyan, BrandIdentity.violet],
          ),
          boxShadow: [
            BoxShadow(
              color: BrandIdentity.cyan.withOpacity(.28),
              blurRadius: 28,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Icon(
          Icons.health_and_safety_rounded,
          color: Colors.white,
          size: size * .62,
        ),
      );
}

class BrandedSplash extends StatefulWidget {
  const BrandedSplash({super.key, required this.child});

  final Widget child;

  @override
  State<BrandedSplash> createState() => _BrandedSplashState();
}

class _BrandedSplashState extends State<BrandedSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..forward();

    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _finished = true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return widget.child;

    final animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );

    return Scaffold(
      backgroundColor: BrandIdentity.midnight,
      body: Center(
        child: FadeTransition(
          opacity: CurvedAnimation(
            parent: _controller,
            curve: Curves.easeOut,
          ),
          child: ScaleTransition(
            scale: animation,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(),
                const SizedBox(height: 22),
                const Text(
                  BrandIdentity.arabicName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                const Text(
                  BrandIdentity.appName,
                  style: TextStyle(
                    color: BrandIdentity.cyan,
                    letterSpacing: 3,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 30),
                const Text(
                  BrandIdentity.developerCredit,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
