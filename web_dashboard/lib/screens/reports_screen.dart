import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../data/csv_export.dart';
import '../data/models.dart';
import '../services/analytics_report_service.dart';
import 'ui_helpers.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _service = AnalyticsReportService();
  String _reportType = 'Weekly';
  bool _byStation = true, _saving = false;
  late DateTime _start, _end;
  late Future<UsageReport> _report;
  late Future<UtilizationResult> _util;

  @override
  void initState() {
    super.initState();
    _setType('Weekly', reload: false);
    _report = _service.generateReport(_reportType, _start, _end);
    _util = _service.getUtilization(_start, _end);
  }

  void _setType(String type, {bool reload = true}) {
    final now = DateTime.now();
    _end = DateTime(now.year, now.month, now.day);
    _reportType = type;
    _start = switch (type) {
      'Daily' => _end,
      'Monthly' => _end.subtract(const Duration(days: 29)),
      _ => _end.subtract(const Duration(days: 6)),
    };
    if (reload) _reload();
  }

  void _reload() => setState(() {
    _report = _service.generateReport(_reportType, _start, _end);
    _util = _service.getUtilization(_start, _end);
  });

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range == null || !mounted) return;
    _start = range.start;
    _end = range.end;
    _reload();
  }

  Future<void> _saveSnapshot() async {
    setState(() => _saving = true);
    await runAction(context, () => _service.generateReport(_reportType, _start, _end, saveSnapshot: true), ok: '$_reportType report snapshot saved.');
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _exportCsv(UsageReport r) async {
    final csv = _service.reportToCsv(r);
    final file = 'chargespot_${r.reportType.toLowerCase()}_${formatDate(r.periodStart)}.csv';
    final downloaded = downloadCsvFile(file, csv);
    await Clipboard.setData(ClipboardData(text: csv));
    if (mounted) {
      notifyUser(
        context,
        downloaded ? 'Downloaded $file (and copied CSV).' : 'CSV report copied to clipboard.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: pageHeader(context, 'Reports & Utilization', onRefresh: _reload, actions: [
          OutlinedButton.icon(onPressed: _pickRange, icon: const Icon(Icons.date_range, size: 18), label: Text('${formatDate(_start)} -> ${formatDate(_end)}')),
          const SizedBox(width: 8),
        ]),
      ),
      const TabBar(tabs: [Tab(text: 'Usage & Revenue'), Tab(text: 'Utilization Ranking')]),
      Expanded(child: TabBarView(children: [_usageTab(), _utilTab()])),
    ]),
  );

  Widget _usageTab() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SegmentedButton<String>(
          segments: [for (final t in kReportTypes) ButtonSegment(value: t, label: Text(t))],
          selected: {_reportType},
          onSelectionChanged: (s) => _setType(s.first),
        ),
        FilledButton.icon(onPressed: _saving ? null : _saveSnapshot, icon: const Icon(Icons.save_outlined, size: 18), label: Text(_saving ? 'Saving...' : 'Save Snapshot')),
      ]),
      const SizedBox(height: 16),
      LoadView(
        future: _report,
        onRetry: _reload,
        builder: (r) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => _exportCsv(r),
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export CSV'),
            ),
          ),
          const SizedBox(height: 10),
          kpiRow([
            KpiCard(title: 'Sessions', value: '${r.totalSessions}', icon: Icons.bolt),
            KpiCard(title: 'Total Energy', value: formatKwh(r.totalEnergyKWh), icon: Icons.battery_charging_full, accent: Colors.blue.shade700),
            KpiCard(title: 'Total Revenue', value: formatMoney(r.totalRevenue), icon: Icons.payments_outlined, accent: Colors.green.shade700),
            KpiCard(title: 'Bookings / Cancels', value: '${r.reservationCount} / ${r.cancellationCount}', icon: Icons.calendar_month, accent: Colors.deepOrange.shade700),
          ]),
          const SizedBox(height: 16),
          simpleTable(
            const ['Date', 'Sessions', 'Energy (kWh)', 'Revenue (SAR)', 'Bookings', 'Cancellations'],
            [
              for (final row in r.dailyBreakdown) [
                Text(formatDate(row.day)),
                Text('${row.sessions}'),
                Text(row.energyKWh.toStringAsFixed(1)),
                Text(row.revenue.toStringAsFixed(2)),
                Text('${row.reservations}'),
                Text('${row.cancellations}'),
              ],
            ],
            numeric: const {1, 2, 3, 4, 5},
          ),
        ]),
      ),
    ],
  );

  Widget _utilTab() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Align(
        alignment: Alignment.centerLeft,
        child: SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Station Ranking')),
            ButtonSegment(value: false, label: Text('Charger Ranking')),
          ],
          selected: {_byStation},
          onSelectionChanged: (s) => setState(() => _byStation = s.first),
        ),
      ),
      const SizedBox(height: 16),
      LoadView(
        future: _util,
        onRetry: _reload,
        builder: (u) {
          final items = _byStation ? u.byStation : u.byCharger;
          if (items.isEmpty) return const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No utilization records for this period.')));
          return simpleTable(
            ['Rank', _byStation ? 'Station' : 'Charger', 'Sessions', 'Occupancy %'],
            [for (var i = 0; i < items.length; i++) [Text('#${i + 1}'), Text(items[i].label), Text('${items[i].totalSessions}'), Text(formatPct(items[i].occupancyPercent))]],
            numeric: const {2, 3},
          );
        },
      ),
    ],
  );
}
