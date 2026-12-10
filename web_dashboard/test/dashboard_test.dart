import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_dashboard/data/models.dart';
import 'package:web_dashboard/screens/admin_login_screen.dart';
import 'package:web_dashboard/screens/ui_helpers.dart';
import 'package:web_dashboard/services/analytics_report_service.dart';

void main() {
  test('validators reject invalid coordinates and prices', () {
    expect(validateLat('24.7136'), isNull);
    expect(validateLat('95'), isNotNull);
    expect(validateLng('46.6753'), isNull);
    expect(validateLng('-200'), isNotNull);
    expect(validatePositivePrice('1.50'), isNull);
    expect(validatePositivePrice('0'), isNotNull);
    expect(validatePositivePrice('-2'), isNotNull);
  });

  test('formatters output expected labels', () {
    expect(formatMoney(12.5), '12.50 SAR');
    expect(formatKwh(14.25), '14.3 kWh');
    expect(formatPct(68.5), '68.5%');
  });

  testWidgets('AdminLoginScreen validates empty credentials', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: dashboardTheme(), home: const AdminLoginScreen()),
    );
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Enter password'), findsOneWidget);
  });

  testWidgets('KpiCard and StatusBadge render labels', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: dashboardTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              KpiCard(title: 'Active Stations', value: '5', icon: Icons.ev_station),
              StatusBadge('OutOfService'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Active Stations'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Out of Service'), findsOneWidget);
  });

  test('Charger.isStale flags occupied chargers with stale heartbeat [IOT-3]', () {
    final old = DateTime.now().subtract(const Duration(minutes: 10));
    final fresh = DateTime.now().subtract(const Duration(minutes: 1));
    final staleOccupied = Charger(
      chargerId: 1, stationId: 1, portId: 'A1', connectorType: 'CCS2', currentType: 'DC',
      pricePerKWh: 1.5, status: 'Occupied', isFlagged: false, lastHeartbeatAt: old,
    );
    final freshOccupied = Charger(
      chargerId: 2, stationId: 1, portId: 'A2', connectorType: 'CCS2', currentType: 'DC',
      pricePerKWh: 1.5, status: 'Occupied', isFlagged: false, lastHeartbeatAt: fresh,
    );
    expect(staleOccupied.isStale(const Duration(minutes: 5)), isTrue);
    expect(freshOccupied.isStale(const Duration(minutes: 5)), isFalse);
  });

  test('reportToCsv outputs daily rows and matching totals [RPT-2, RPT-4]', () {
    final report = UsageReport(
      reportType: 'Weekly',
      periodStart: DateTime(2026, 12, 1),
      periodEnd: DateTime(2026, 12, 2),
      generatedAt: DateTime(2026, 12, 2),
      totalSessions: 3,
      totalEnergyKWh: 50.0,
      totalRevenue: 90.0,
      utilizationRate: 12.5,
      reservationCount: 4,
      cancellationCount: 1,
      dailyBreakdown: [
        DailyReportRow(day: DateTime(2026, 12, 1), sessions: 1, energyKWh: 20.0, revenue: 36.0, reservations: 2, cancellations: 1),
        DailyReportRow(day: DateTime(2026, 12, 2), sessions: 2, energyKWh: 30.0, revenue: 54.0, reservations: 2, cancellations: 0),
      ],
    );
    final csv = AnalyticsReportService().reportToCsv(report);
    expect(csv, contains('2026-12-01,1,20.00,36.00,2,1'));
    expect(csv, contains('TOTAL,3,50.00,90.00,4,1'));
  });

  testWidgets('AdminLoginScreen renders password recovery mode [AUTH-3]', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: dashboardTheme(), home: const AdminLoginScreen(recovering: true)),
    );
    expect(find.text('Set New Password'), findsOneWidget);
    expect(find.text('Update Password'), findsOneWidget);
  });
}
