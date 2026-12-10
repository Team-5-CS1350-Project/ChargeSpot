import '../data/models.dart';
import '../data/supabase_client.dart';

typedef UtilizationResult = ({
  List<UtilizationItem> byStation,
  List<UtilizationItem> byCharger,
});

class AnalyticsReportService {
  DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  List<DateTime> _daysBetween(DateTime start, DateTime end) {
    final to = _day(end).add(const Duration(days: 1));
    return [for (var d = _day(start); d.isBefore(to); d = d.add(const Duration(days: 1))) d];
  }

  Future<DashboardSummary> getDashboardSummary() async {
    final todayUtc = _day(DateTime.now()).toUtc().toIso8601String();
    final (stations, sessions, payments, chargers, drivers) = await (
      supabase.from('stations').select('station_id').eq('status', 'Active'),
      supabase.from('charging_sessions').select('session_id').gte('started_at', todayUtc),
      supabase.from('payments').select('amount').eq('status', 'Paid').gte('paid_at', todayUtc),
      supabase.from('chargers').select(),
      supabase.from('users').select('id').eq('role', 'Driver'),
    ).wait;

    final flaggedCount = chargers
        .map(Charger.fromJson)
        .where((c) =>
            c.isFlagged ||
            c.status == 'OutOfService' ||
            c.isStale(AppConfig.staleHeartbeatThreshold))
        .length;

    return DashboardSummary(
      activeStations: stations.length,
      sessionsToday: sessions.length,
      revenueToday: payments.fold(0.0, (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0)),
      flaggedChargers: flaggedCount,
      totalDrivers: drivers.length,
    );
  }

  Future<UtilizationResult> getUtilization(DateTime start, DateTime end) async {
    final from = _day(start), to = _day(end).add(const Duration(days: 1));
    final now = DateTime.now();
    final windowMins = to.difference(from).inMinutes.clamp(1, 1 << 30);

    final (stations, sessions) = await (
      supabase.from('stations').select('station_id, name, chargers(charger_id, port_id)'),
      supabase
          .from('charging_sessions')
          .select('charger_id, started_at, ended_at')
          .gte('started_at', from.toUtc().toIso8601String())
          .lt('started_at', to.toUtc().toIso8601String()),
    ).wait;

    final mins = <int, double>{}, counts = <int, int>{};
    final effectiveTo = to.isBefore(now) ? to : now;
    for (final s in sessions) {
      final cid = (s['charger_id'] as num).toInt();
      final rawStart = DateTime.parse(s['started_at']).toLocal();
      final rawEnd = s['ended_at'] != null ? DateTime.parse(s['ended_at']).toLocal() : effectiveTo;
      final st = rawStart.isBefore(from) ? from : rawStart;
      final en = rawEnd.isAfter(to) ? to : rawEnd;
      if (en.isBefore(st)) continue;
      mins[cid] = (mins[cid] ?? 0) + en.difference(st).inMinutes.clamp(1, windowMins);
      counts[cid] = (counts[cid] ?? 0) + 1;
    }

    final byStation = <UtilizationItem>[], byCharger = <UtilizationItem>[];
    for (final st in stations) {
      final sid = (st['station_id'] as num).toInt();
      final name = st['name'] as String? ?? 'Station $sid';
      final chargers = (st['chargers'] as List?) ?? const [];
      var stMins = 0.0;
      var stSessions = 0;

      for (final ch in chargers) {
        final cid = (ch['charger_id'] as num).toInt();
        final m = mins[cid] ?? 0, c = counts[cid] ?? 0;
        stMins += m;
        stSessions += c;
        byCharger.add(UtilizationItem(
          id: cid,
          label: '$name · ${ch['port_id'] ?? '#$cid'}',
          totalSessions: c,
          occupancyPercent: (m / windowMins * 100).clamp(0, 100),
        ));
      }
      final denom = (chargers.isEmpty ? 1 : chargers.length) * windowMins;
      byStation.add(UtilizationItem(
        id: sid,
        label: name,
        totalSessions: stSessions,
        occupancyPercent: (stMins / denom * 100).clamp(0, 100),
      ));
    }

    byStation.sort((a, b) => b.occupancyPercent.compareTo(a.occupancyPercent));
    byCharger.sort((a, b) => b.occupancyPercent.compareTo(a.occupancyPercent));
    return (byStation: byStation, byCharger: byCharger);
  }

  Future<List<DailyTrendPoint>> getBookingTrends(DateTime start, DateTime end) async {
    final from = _day(start), to = _day(end).add(const Duration(days: 1));
    final rows = await supabase
        .from('reservations')
        .select('start_time, status')
        .gte('start_time', from.toUtc().toIso8601String())
        .lt('start_time', to.toUtc().toIso8601String());

    final map = {for (final d in _daysBetween(start, end)) d: [0, 0, 0]};
    for (final r in rows) {
      final c = map[_day(DateTime.parse(r['start_time']).toLocal())];
      if (c == null) continue;
      c[0]++;
      if (r['status'] == 'Cancelled') c[1]++;
      if (r['status'] == 'Expired') c[2]++;
    }
    return [
      for (final e in map.entries)
        DailyTrendPoint(day: e.key, bookings: e.value[0], cancellations: e.value[1], noShows: e.value[2]),
    ];
  }

  Future<UsageReport> generateReport(
    String reportType,
    DateTime start,
    DateTime end, {
    bool saveSnapshot = false,
  }) async {
    final from = _day(start), to = _day(end).add(const Duration(days: 1));
    final fromIso = from.toUtc().toIso8601String(), toIso = to.toUtc().toIso8601String();

    final (sessions, payments, reservations, util) = await (
      supabase.from('charging_sessions').select('started_at, energy_delivered_kwh').gte('started_at', fromIso).lt('started_at', toIso),
      supabase.from('payments').select('paid_at, amount').eq('status', 'Paid').gte('paid_at', fromIso).lt('paid_at', toIso),
      supabase.from('reservations').select('start_time, status').gte('start_time', fromIso).lt('start_time', toIso),
      getUtilization(from, end),
    ).wait;

    // Per-day counters: [sessions, reservations, cancellations] & [kwh, revenue]
    final days = _daysBetween(from, end);
    final ints = {for (final d in days) d: [0, 0, 0]};
    final nums = {for (final d in days) d: [0.0, 0.0]};

    for (final s in sessions) {
      final d = _day(DateTime.parse(s['started_at']).toLocal());
      ints[d]?[0]++;
      nums[d]?[0] += (s['energy_delivered_kwh'] as num?)?.toDouble() ?? 0;
    }
    for (final p in payments) {
      if (p['paid_at'] == null) continue;
      nums[_day(DateTime.parse(p['paid_at']).toLocal())]?[1] += (p['amount'] as num?)?.toDouble() ?? 0;
    }
    for (final r in reservations) {
      final d = _day(DateTime.parse(r['start_time']).toLocal());
      ints[d]?[1]++;
      if (r['status'] == 'Cancelled') ints[d]?[2]++;
    }

    final daily = [
      for (final d in days)
        DailyReportRow(
          day: d,
          sessions: ints[d]![0],
          energyKWh: nums[d]![0],
          revenue: nums[d]![1],
          reservations: ints[d]![1],
          cancellations: ints[d]![2],
        ),
    ];

    final avgUtil = util.byCharger.isEmpty
        ? 0.0
        : util.byCharger.fold(0.0, (s, i) => s + i.occupancyPercent) / util.byCharger.length;

    final report = UsageReport(
      reportType: reportType,
      periodStart: from,
      periodEnd: _day(end),
      generatedAt: DateTime.now(),
      totalSessions: daily.fold(0, (s, r) => s + r.sessions),
      totalEnergyKWh: daily.fold(0.0, (s, r) => s + r.energyKWh),
      totalRevenue: daily.fold(0.0, (s, r) => s + r.revenue),
      utilizationRate: avgUtil,
      reservationCount: daily.fold(0, (s, r) => s + r.reservations),
      cancellationCount: daily.fold(0, (s, r) => s + r.cancellations),
      dailyBreakdown: daily,
    );

    if (saveSnapshot) {
      await supabase.from('reports').insert({
        'admin_id': supabase.auth.currentUser?.id,
        'report_type': reportType,
        'period_start': _isoDate(report.periodStart),
        'period_end': _isoDate(report.periodEnd),
        'total_sessions': report.totalSessions,
        'total_energy_kwh': double.parse(report.totalEnergyKWh.toStringAsFixed(3)),
        'total_revenue': double.parse(report.totalRevenue.toStringAsFixed(2)),
        'utilization_rate': double.parse(report.utilizationRate.toStringAsFixed(2)),
        'reservation_count': report.reservationCount,
        'cancellation_count': report.cancellationCount,
      });
    }
    return report;
  }

  /// Formats a usage report into CSV matching the on-screen report [RPT-4].
  String reportToCsv(UsageReport r) {
    final buf = StringBuffer(
      'Date,Sessions,Energy_kWh,Revenue_SAR,Bookings,Cancellations\n',
    );
    for (final row in r.dailyBreakdown) {
      buf.writeln(
        '${_isoDate(row.day)},${row.sessions},${row.energyKWh.toStringAsFixed(2)},'
        '${row.revenue.toStringAsFixed(2)},${row.reservations},${row.cancellations}',
      );
    }
    buf.writeln(
      'TOTAL,${r.totalSessions},${r.totalEnergyKWh.toStringAsFixed(2)},'
      '${r.totalRevenue.toStringAsFixed(2)},${r.reservationCount},${r.cancellationCount}',
    );
    return buf.toString();
  }
}
