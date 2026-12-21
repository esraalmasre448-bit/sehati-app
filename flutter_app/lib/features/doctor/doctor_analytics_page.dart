import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';

class DoctorAnalyticsPage extends StatefulWidget {
  const DoctorAnalyticsPage({super.key});

  @override
  State<DoctorAnalyticsPage> createState() => _DoctorAnalyticsPageState();
}

class _DoctorAnalyticsPageState extends State<DoctorAnalyticsPage> {
  final ApiClient api = ApiClient();
  late Future<Map<String, dynamic>> future;
  int rangeDays = 30;

  String _dateKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<Map<String, dynamic>> _load() {
    final to = DateTime.now();
    final from = to.subtract(Duration(days: rangeDays - 1));
    return api.get('/api/v1/doctor/analytics', query: {
      'from': _dateKey(from),
      'to': _dateKey(to),
    });
  }

  void _reload() => setState(() => future = _load());

  void _changeRange(int days) {
    if (rangeDays == days) return;
    setState(() {
      rangeDays = days;
      future = _load();
    });
  }

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('إحصائيات العيادة'),
          actions: [
            IconButton(
              tooltip: 'تحديث الإحصائيات',
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder<Map<String, dynamic>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              final error = snapshot.error;
              final message = error is ApiException
                  ? error.message
                  : 'تعذر تحميل الإحصائيات.';
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 42),
                      const SizedBox(height: 12),
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _reload,
                        icon: const Icon(Icons.refresh),
                        label: const Text('إعادة المحاولة'),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            final data = snapshot.data!;
            final summary = data['summary'] is Map
                ? Map<String, dynamic>.from(data['summary'] as Map)
                : <String, dynamic>{};
            final daily = data['daily'] is List
                ? (data['daily'] as List)
                    .whereType<Map>()
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList()
                : <Map<String, dynamic>>[];
            final revenue = data['revenueByCurrency'] is List
                ? (data['revenueByCurrency'] as List)
                    .whereType<Map>()
                    .map((item) => Map<String, dynamic>.from(item))
                    .toList()
                : <Map<String, dynamic>>[];

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'الأرقام محسوبة من مواعيد حسابك فقط.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _rangeChip(7, '7 أيام'),
                    _rangeChip(30, '30 يوم'),
                    _rangeChip(90, '3 أشهر'),
                    _rangeChip(365, 'سنة'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'الفترة: ${data['from'] ?? ''} — ${data['to'] ?? ''}',
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.start,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 560 ? 3 : 2;
                    final width =
                        (constraints.maxWidth - (columns - 1) * 10) / columns;
                    final metrics = <(String, String, IconData)>[
                      ('إجمالي المواعيد', _number(summary['total']), Icons.event),
                      ('بانتظار الموافقة', _number(summary['pending']), Icons.hourglass_top),
                      ('مؤكدة', _number(summary['confirmed']), Icons.event_available),
                      ('مكتملة', _number(summary['completed']), Icons.check_circle_outline),
                      ('ملغاة', _number(summary['cancelled']), Icons.event_busy),
                      ('مرضى مختلفون', _number(summary['uniquePatients']), Icons.groups_outlined),
                    ];
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: metrics
                          .map((metric) => SizedBox(
                                width: width,
                                child: _MetricCard(
                                  label: metric.$1,
                                  value: metric.$2,
                                  icon: metric.$3,
                                ),
                              ))
                          .toList(),
                    );
                  },
                ),
                const SizedBox(height: 20),
                Text('المبالغ التي سجلتها يدوياً',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'هذه مبالغ أدخلها الطبيب بعد استلامها، وليست تحققاً إلكترونياً من الدفع. كل عملة معروضة بشكل مستقل.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (revenue.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('لا توجد مبالغ مسجلة في هذه الفترة.'),
                  ),
                ...revenue.map((item) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.payments_outlined),
                        title: Text(
                            '${_amount(item['amount'])} ${item['currency'] ?? ''}'),
                        subtitle: Text(
                            'عدد المواعيد: ${_number(item['appointments'])}'),
                      ),
                    )),
                const SizedBox(height: 20),
                Text('النشاط اليومي',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (daily.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('لا توجد مواعيد في هذه الفترة.'),
                  )
                else
                  DoctorAnalyticsDailyActivity(items: daily),
              ],
            );
          },
        ),
      );

  Widget _rangeChip(int days, String label) => ChoiceChip(
        label: Text(label),
        selected: rangeDays == days,
        onSelected: (_) => _changeRange(days),
      );

  String _number(dynamic value) =>
      value is num ? value.toInt().toString() : '0';

  String _amount(dynamic value) {
    if (value is! num) return '0';
    return value.toStringAsFixed(2);
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(value,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      )),
              const SizedBox(height: 4),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
}

/// Accessible daily totals with a visual comparison against the busiest day.
class DoctorAnalyticsDailyActivity extends StatelessWidget {
  const DoctorAnalyticsDailyActivity({super.key, required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final maxTotal = items.fold<int>(0, (max, item) {
      final value = item['total'];
      final total = value is num ? value.toInt() : 0;
      return total > max ? total : max;
    });

    return Column(
      children: items.map((item) {
        final totalValue = item['total'];
        final completedValue = item['completed'];
        final total = totalValue is num ? totalValue.toInt() : 0;
        final completed =
            completedValue is num ? completedValue.toInt() : 0;
        final ratio = maxTotal == 0 ? 0.0 : total / maxTotal;
        final date = (item['date'] ?? '').toString();

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(date,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.start),
                  ),
                  Text('$total موعد · مكتملة $completed'),
                ],
              ),
              const SizedBox(height: 6),
              Semantics(
                label: '$date: $total موعد، مكتملة $completed',
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
