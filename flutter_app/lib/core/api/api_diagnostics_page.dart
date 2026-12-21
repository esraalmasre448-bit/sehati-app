import 'package:flutter/material.dart';
import 'api_client.dart';
import 'api_config.dart';

class ApiDiagnosticsPage extends StatefulWidget {
  const ApiDiagnosticsPage({super.key});

  @override
  State<ApiDiagnosticsPage> createState() => _ApiDiagnosticsPageState();
}

class _ApiDiagnosticsPageState extends State<ApiDiagnosticsPage> {
  bool checking = false;
  String result = 'لم يتم الفحص بعد.';
  bool? healthy;

  String get safeBaseUrl {
    final uri = Uri.tryParse(ApiConfig.baseUrl.trim());
    if (uri == null || uri.host.isEmpty) return 'غير مضبوط';
    final path = uri.path.isEmpty ? '' : uri.path;
    return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null, path: path).toString();
  }

  Future<void> checkHealth() async {
    setState(() {
      checking = true;
      healthy = null;
      result = 'جارٍ فحص /healthz...';
    });
    final api = ApiClient();
    try {
      final response = await api.get('/healthz', auth: false);
      final ok = response['status']?.toString().toLowerCase() == 'ok';
      if (!mounted) return;
      setState(() {
        healthy = ok;
        result = ok ? 'الخادم يعمل: status ok' : 'وصل رد من الخادم لكن حالته ليست ok.';
      });
    } on ApiConfigurationException catch (error) {
      if (!mounted) return;
      setState(() {
        healthy = false;
        result = error.message;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        healthy = false;
        result = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        healthy = false;
        result = 'تعذر إكمال فحص الخادم.';
      });
    } finally {
      api.close();
      if (mounted) setState(() => checking = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تشخيص اتصال صحتي')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.dns_outlined),
              title: Text('عنوان API المستخدم'),
              subtitle: Text('يُعرض اسم المضيف والمسار فقط، دون بيانات اعتماد أو معاملات URL.'),
            ),
            SelectableText(safeBaseUrl, textDirection: TextDirection.ltr),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                healthy == null ? Icons.help_outline : healthy! ? Icons.check_circle_outline : Icons.error_outline,
                color: healthy == null ? null : healthy! ? Colors.green : Theme.of(context).colorScheme.error,
              ),
              title: const Text('فحص الخادم /healthz'),
              subtitle: Text(result),
            ),
            FilledButton.icon(
              onPressed: checking ? null : checkHealth,
              icon: checking
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              label: const Text('فحص الاتصال'),
            ),
          ],
        ),
      );
}
