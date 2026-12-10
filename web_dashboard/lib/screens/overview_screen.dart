import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../services/analytics_report_service.dart';
import 'ui_helpers.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key, required this.onOpenFaults});
  final VoidCallback onOpenFaults;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  final _service = AnalyticsReportService();
  String _period = '7d';
  late DateTime _start, _end;
  late Future<(DashboardSummary, UtilizationResult, List<DailyTrendPoint>)> _data;

  @override
  void initState() {
    super.initState();
    _applyPeriod('7d', reload: false);
    _data = _load();
  }

  void _applyPeriod(String p, {bool reload = true}) {
    final now = DateTime.now();
    _end = DateTime(now.year, now.month, now.day);
    _period = p;
    _start = switch (p) {
      'today' => _end,
      '30d' => _end.subtract(const Duration(days: 29)),
      _ => _end.subtract(const Duration(days: 6)),
    };
    if (reload) setState(() { _data = _load(); });
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2025),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range == null || !mounted) return;
    setState(() {
      _period = 'custom';
      _start = range.start;
      _end = range.end;
      _data = _load();
    });
  }

  Future<(DashboardSummary, UtilizationResult, List<DailyTrendPoint>)> _load() => (
    _service.getDashboardSummary(),
    _service.getUtilization(_start, _end),
    _service.getBookingTrends(_start, _end),
  ).wait;

  @override
  Widget build(BuildContext context) => LoadView(
    future: _data,
    onRetry: () => setState(() { _data = _load(); }),
    builder: (tuple) {
      final (s, util, trends) = tuple;
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          pageHeader(context, 'Dashboard Overview', onRefresh: () => setState(() { _data = _load(); })),
          const SizedBox(height: 12),
          if (s.flaggedChargers > 0) ...[
            MaterialBanner(
              backgroundColor: Colors.red.shade50,
              leading: Icon(Icons.warning_amber_rounded, color: Colors.red.shade700),
              content: Text('${s.flaggedChargers} charger(s) flagged or Out of Service.', style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600)),
              actions: [TextButton(onPressed: widget.onOpenFaults, child: const Text('Inspect Faults'))],
            ),
            const SizedBox(height: 14),
          ],
          kpiRow([
            KpiCard(title: 'Active Stations', value: '${s.activeStations}', icon: Icons.ev_station),
            KpiCard(title: 'Sessions Today', value: '${s.sessionsToday}', icon: Icons.bolt, accent: Colors.blue.shade700),
            KpiCard(title: 'Revenue Today', value: formatMoney(s.revenueToday), icon: Icons.payments_outlined, accent: Colors.green.shade700),
            KpiCard(title: 'Flagged Chargers', value: '${s.flaggedChargers}', icon: Icons.report_problem_outlined, accent: s.flaggedChargers > 0 ? Colors.red.shade700 : Colors.grey.shade700),
          ]),
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(value: 'today', label: Text('Today')),
                  ButtonSegment(value: '7d', label: Text('7 Days')),
                  ButtonSegment(value: '30d', label: Text('30 Days')),
                ],
                selected: _period == 'custom' ? const <String>{} : {_period},
                onSelectionChanged: (v) { if (v.isNotEmpty) _applyPeriod(v.first); },
              ),
              OutlinedButton.icon(
                onPressed: _pickRange,
                icon: const Icon(Icons.date_range, size: 18),
                label: Text('${formatDate(_start)} -> ${formatDate(_end)}'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Charger Utilization by Station', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  if (util.byStation.isEmpty)
                    const Text('No station utilization data for this period.')
                  else
                    for (final item in util.byStation) Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        Expanded(flex: 3, child: Text(item.label)),
                        Expanded(flex: 5, child: LinearProgressIndicator(value: (item.occupancyPercent / 100).clamp(0, 1), minHeight: 10, borderRadius: BorderRadius.circular(6))),
                        const SizedBox(width: 12),
                        SizedBox(width: 110, child: Text('${formatPct(item.occupancyPercent)} (${item.totalSessions})', textAlign: TextAlign.end)),
                      ]),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Reservation & Cancellation Trends', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _TrendsChart(trends: trends),
          const SizedBox(height: 12),
          simpleTable(
            const ['Date', 'Bookings', 'Cancelled', 'No-Shows'],
            [for (final t in trends) [Text(formatDate(t.day)), Text('${t.bookings}'), Text('${t.cancellations}'), Text('${t.noShows}')]],
            numeric: const {1, 2, 3},
          ),
        ],
      );
    },
  );
}

class _TrendsChart extends StatelessWidget {
  const _TrendsChart({required this.trends});
  final List<DailyTrendPoint> trends;

  @override
  Widget build(BuildContext context) {
    final maxVal = trends.fold<int>(1, (m, t) => [m, t.bookings, t.cancellations, t.noShows].reduce((a, b) => a > b ? a : b));
    Widget legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ]);
    Widget bar(int v, Color c, String tip) => Tooltip(
      message: tip,
      child: Container(
        width: 10,
        height: (v / maxVal * 96).clamp(v > 0 ? 4.0 : 2.0, 96.0),
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3)),
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 14, children: [
            legend(kOrange, 'Bookings'),
            legend(Colors.red.shade600, 'Cancelled'),
            legend(Colors.amber.shade700, 'No-Shows'),
          ]),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final t in trends) Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      height: 100,
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        bar(t.bookings, kOrange, 'Bookings: ${t.bookings}'),
                        const SizedBox(width: 2),
                        bar(t.cancellations, Colors.red.shade600, 'Cancelled: ${t.cancellations}'),
                        const SizedBox(width: 2),
                        bar(t.noShows, Colors.amber.shade700, 'No-Shows: ${t.noShows}'),
                      ]),
                    ),
                    const SizedBox(height: 6),
                    Text('${t.day.month}/${t.day.day}', style: const TextStyle(fontSize: 11)),
                  ]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
