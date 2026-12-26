import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shows the Kotlin-equivalent first-run guide once for each signed-in account.
class FirstRunGuideGate extends StatefulWidget {
  const FirstRunGuideGate({
    super.key,
    required this.userId,
    required this.accountType,
    required this.child,
  });

  final String userId;
  final String accountType;
  final Widget child;

  @override
  State<FirstRunGuideGate> createState() => _FirstRunGuideGateState();
}

class _FirstRunGuideGateState extends State<FirstRunGuideGate> {
  String get _preferenceKey => 'sehati_first_run_guide_seen_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _showIfNeeded();
  }

  Future<void> _showIfNeeded() async {
    if (widget.userId.trim().isEmpty) return;
    final preferences = await SharedPreferences.getInstance();
    if (!mounted || preferences.getBool(_preferenceKey) == true) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _FirstRunGuideDialog(
          accountType: widget.accountType,
          onFinish: () async {
            await preferences.setBool(_preferenceKey, true);
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _FirstRunGuideDialog extends StatefulWidget {
  const _FirstRunGuideDialog({
    required this.accountType,
    required this.onFinish,
  });

  final String accountType;
  final Future<void> Function() onFinish;

  @override
  State<_FirstRunGuideDialog> createState() => _FirstRunGuideDialogState();
}

class _FirstRunGuideDialogState extends State<_FirstRunGuideDialog> {
  int _index = 0;

  static const _patientSteps = <String>[
    'ابحث عن الطبيب حسب الاختصاص والمدينة.',
    'افتح ملف الطبيب وراجع العنوان وأوقات الاستقبال.',
    'اختر الموعد المناسب وأرسل طلب الحجز.',
    'انتظر موافقة الطبيب، ثم تابع رقم دورك وحالة الموعد.',
    'تابع رسائل الطبيب والوصفات وطلبات التحاليل من داخل التطبيق.',
  ];

  static const _doctorSteps = <String>[
    'أكمل ملفك المهني وصورة الحساب والاختصاص والمدينة.',
    'حدّد عنوان العيادة وأيام وساعات الاستقبال وأجرة الكشفية.',
    'تابع طلبات الحجز ووافق على الموعد قبل تأكيده للمريض.',
    'أدر قائمة الانتظار، وأرسل الوصفات وطلبات التحاليل من ملف المريض.',
    'عند التجديد اختر المدة، حوّل المبلغ عبر شام كاش باستخدام الكود أو QR، ثم أرسل إثبات الحوالة للإدارة عبر واتساب وانتظر تأكيد التفعيل.',
  ];

  List<String> get _steps =>
      widget.accountType == 'doctor' || widget.accountType == 'clinic'
          ? _doctorSteps
          : _patientSteps;

  Future<void> _finish() => widget.onFinish();

  @override
  Widget build(BuildContext context) {
    final lastStep = _index == _steps.length - 1;
    return AlertDialog(
      icon: const Icon(Icons.explore_outlined),
      title: Text(_index == 0 ? 'أهلاً بك في الطريق الصحي' : 'دليل الاستخدام'),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'الخطوة ${_index + 1} من ${_steps.length}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  _steps[_index],
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
              const SizedBox(height: 18),
              LinearProgressIndicator(value: (_index + 1) / _steps.length),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _finish,
          child: const Text('تخطي'),
        ),
        FilledButton(
          onPressed: lastStep
              ? _finish
              : () => setState(() => _index += 1),
          child: Text(lastStep ? 'إنهاء' : 'التالي'),
        ),
      ],
    );
  }
}
