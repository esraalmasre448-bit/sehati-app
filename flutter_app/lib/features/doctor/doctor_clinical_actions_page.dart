import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/speech/arabic_transcript.dart';
import '../../core/api/api_client.dart';

class DoctorClinicalActionsPage extends StatefulWidget {
  const DoctorClinicalActionsPage({super.key, required this.appointment});
  final Map<String, dynamic> appointment;
  @override
  State<DoctorClinicalActionsPage> createState() => _DoctorClinicalActionsPageState();
}

class _DoctorClinicalActionsPageState extends State<DoctorClinicalActionsPage>
    with SingleTickerProviderStateMixin {
  final api = ApiClient();
  final SpeechToText speech = SpeechToText();
  bool speechAvailable = false;
  bool dictating = false;
  String speechMessage = '';
  late final TabController tabs = TabController(length: 2, vsync: this);
  final diagnosis = TextEditingController();
  final instructions = TextEditingController();
  final medicine = TextEditingController();
  final dose = TextEditingController();
  final frequency = TextEditingController();
  final duration = TextEditingController();
  final labRequest = TextEditingController();
  final summary = TextEditingController();
  final recommendations = TextEditingController();
  String documentKind = 'rx';
  bool busy = false;
  String message = '';

  @override
  void dispose() {
    speech.cancel();
    tabs.dispose();
    for (final c in [diagnosis, instructions, medicine, dose, frequency,
      duration, labRequest, summary, recommendations]) {
      c.dispose();
    }
    api.close();
    super.dispose();
  }

  Future<void> toggleDictation(TextEditingController target) async {
    if (dictating) {
      await speech.stop();
      if (mounted) setState(() => dictating = false);
      return;
    }
    setState(() => speechMessage = '');
    try {
      if (!speechAvailable) {
        final available = await speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              setState(() => dictating = false);
            }
          },
          onError: (error) {
            if (!mounted) return;
            setState(() {
              dictating = false;
              speechMessage = 'تعذر الإملاء الصوتي: ${error.errorMsg}';
            });
          },
        );
        if (!mounted) return;
        speechAvailable = available;
      }
      if (!speechAvailable) {
        setState(() => speechMessage = 'خدمة التعرف على الكلام غير متاحة على هذا الجهاز.');
        return;
      }
      final installedLocales = await speech.locales();
      final arabicLocale = selectArabicSpeechLocale(
        installedLocales.map((locale) => locale.localeId),
      );
      if (arabicLocale == null) {
        if (mounted) {
          setState(() => speechMessage =
              'لغة الإملاء العربية غير مثبتة في خدمة التعرف على الكلام على هذا الجهاز.');
        }
        return;
      }
      final baseText = target.text;
      await speech.listen(
        localeId: arabicLocale,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 5),
        onResult: (result) {
          if (!mounted || result.recognizedWords.trim().isEmpty) return;
          setState(() {
            target.text = appendArabicTranscript(baseText, result.recognizedWords);
            target.selection = TextSelection.collapsed(offset: target.text.length);
          });
        },
      );
      if (mounted) setState(() => dictating = true);
    } catch (_) {
      if (mounted) setState(() {
        dictating = false;
        speechMessage = 'تعذر تشغيل الميكروفون. تحقق من الإذن وخدمة التعرف على الكلام.';
      });
    }
  }

  Future<void> prescription() async {
    final isLab = documentKind == 'lab';
    if (isLab ? labRequest.text.trim().isEmpty :
        (diagnosis.text.trim().isEmpty || medicine.text.trim().isEmpty)) {
      setState(() => message = isLab
          ? 'اكتب التحاليل المطلوبة أولاً.'
          : 'التشخيص واسم دواء واحد على الأقل مطلوبان.');
      return;
    }
    final preview = isLab
        ? labRequest.text.trim()
        : '${diagnosis.text.trim()}\n${medicine.text.trim()} — ${dose.text.trim()} — ${frequency.text.trim()} — ${duration.text.trim()}';
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isLab ? 'مراجعة طلب التحاليل' : 'مراجعة الوصفة الطبية'),
        content: Text('المريض: ${widget.appointment['patientName'] ?? 'المريض'}\n\n$preview\n\nسيُحفظ المستند في ملف المريض المرتبط بهذا الموعد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('رجوع للتعديل')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('اعتماد وإرسال')),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    setState(() { busy = true; message = ''; });
    try {
      await api.post('/api/v1/doctor/prescriptions', body: {
        'patientId': widget.appointment['patientId'],
        'appointmentId': widget.appointment['id'],
        'kind': documentKind,
        'diagnosis': isLab ? 'طلب تحاليل' : diagnosis.text.trim(),
        'instructions': instructions.text.trim(),
        'documentText': isLab ? labRequest.text.trim() : '',
        'items': isLab ? <Map<String, dynamic>>[] : [
          {'medicine': medicine.text.trim(), 'dose': dose.text.trim(),
            'frequency': frequency.text.trim(), 'duration': duration.text.trim()}
        ],
      });
      if (mounted) {
        setState(() => message = isLab
            ? 'تم إرسال طلب التحاليل وربطه بالموعد.'
            : 'تم إنشاء الوصفة وإضافتها إلى ملف المريض.');
        if (isLab) labRequest.clear();
        else { diagnosis.clear(); instructions.clear(); medicine.clear();
          dose.clear(); frequency.clear(); duration.clear(); }
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر إنشاء المستند.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> saveSummary() async {
    if (summary.text.trim().isEmpty && diagnosis.text.trim().isEmpty &&
        recommendations.text.trim().isEmpty) {
      setState(() => message = 'أدخل ملخصاً أو تشخيصاً أو توصيات.');
      return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await api.post('/api/v1/doctor/appointments/${widget.appointment['id']}/summary',
          body: {'summary': summary.text.trim(),
            'diagnosis': diagnosis.text.trim(),
            'recommendations': recommendations.text.trim()});
      if (mounted) setState(() => message = 'تم حفظ ملخص الزيارة.');
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر حفظ الملخص.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(TextEditingController c, String label, {int lines = 1}) =>
      Padding(padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: TextField(controller: c, maxLines: lines, readOnly: dictating,
            decoration: InputDecoration(labelText: label))),
          IconButton(
            tooltip: dictating ? 'إيقاف الإملاء' : 'إملاء عربي',
            onPressed: busy ? null : () => toggleDictation(c),
            icon: Icon(dictating ? Icons.mic : Icons.mic_none,
              color: dictating ? Theme.of(context).colorScheme.error : null),
          ),
        ]));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('التوثيق الطبي'),
      bottom: TabBar(controller: tabs, tabs: const [
        Tab(text: 'وصفة / تحاليل'), Tab(text: 'ملخص الزيارة') ])),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Align(alignment: Alignment.centerRight,
          child: Text('المريض: ${widget.appointment['patientName'] ?? ''}',
            style: Theme.of(context).textTheme.titleMedium))),
      Expanded(child: TabBarView(controller: tabs, children: [
        ListView(padding: const EdgeInsets.all(16), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'rx', label: Text('وصفة دوائية'),
                icon: Icon(Icons.medication_outlined)),
              ButtonSegment(value: 'lab', label: Text('طلب تحاليل'),
                icon: Icon(Icons.science_outlined)),
            ],
            selected: {documentKind},
            onSelectionChanged: busy ? null : (v) =>
                setState(() { documentKind = v.first; message = ''; }),
          ),
          const SizedBox(height: 16),
          if (documentKind == 'rx') ...[
            field(diagnosis, 'التشخيص', lines: 2),
            field(instructions, 'تعليمات عامة', lines: 2),
            field(medicine, 'اسم الدواء'),
            field(dose, 'الجرعة'),
            field(frequency, 'عدد مرات الاستخدام'),
            field(duration, 'المدة'),
          ] else
            field(labRequest, 'التحاليل المطلوبة بالتفصيل', lines: 6),
          FilledButton.icon(onPressed: busy ? null : prescription,
            icon: const Icon(Icons.send_outlined),
            label: Text(busy ? 'جارٍ الحفظ...' : 'مراجعة واعتماد وإرسال')),
        ]),
        ListView(padding: const EdgeInsets.all(16), children: [
          field(diagnosis, 'التشخيص', lines: 2),
          field(summary, 'ملخص الزيارة', lines: 5),
          field(recommendations, 'التوصيات', lines: 4),
          FilledButton(onPressed: busy ? null : saveSummary,
            child: const Text('حفظ الملخص')),
        ]),
      ])),
      if (speechMessage.isNotEmpty)
        Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(speechMessage, textAlign: TextAlign.center)),
      if (message.isNotEmpty)
        Padding(padding: const EdgeInsets.all(16),
          child: Text(message, textAlign: TextAlign.center)),
    ]),
  );
}
