import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web_dashboard/screens/admin_login_screen.dart';
import 'package:web_dashboard/screens/ui_helpers.dart';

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
}
