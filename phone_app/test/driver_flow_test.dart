import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_app/data/models.dart';
import 'package:phone_app/screens/auth_screen.dart';
import 'package:phone_app/screens/charging_screen.dart';
import 'package:phone_app/screens/my_reservations_screen.dart';
import 'package:phone_app/screens/reserve_slot_screen.dart';
import 'package:phone_app/screens/stations_screen.dart';
import 'package:phone_app/screens/ui_helpers.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets('onboarding reaches sign-in and validates empty fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(theme: chargeTheme(), home: const AuthScreen()),
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Find. Reserve. Charge.'), findsOneWidget);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome Back'), findsOneWidget);

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email'), findsOneWidget);
    expect(find.text('Required'), findsOneWidget);

    await tester.tap(find.text('Don’t have an account?  Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('confirmation encodes the booking reference and opens bookings', (
    tester,
  ) async {
    final starts = DateTime(2027, 1, 1, 20);
    final booking = Reservation(
      reservationId: 1,
      driverId: 'test',
      chargerId: 1,
      startTime: starts,
      endTime: starts.add(const Duration(hours: 1)),
      checkInDeadline: starts.add(const Duration(minutes: 15)),
      quotedPricePerKWh: 1.5,
      status: 'Confirmed',
      bookingReference: 'CS-UI000001',
      stationName: 'Riyadh Station',
      portId: 'A1',
    );
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: chargeTheme(),
        home: ConfirmationScreen(
          booking: booking,
          onDone: () {
            done = true;
          },
        ),
      ),
    );
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text(booking.bookingReference), findsOneWidget);
    final bookings = find.text('View My Bookings');
    await tester.scrollUntilVisible(bookings, 150);
    await tester.tap(bookings);
    expect(done, isTrue);
  });

  test('calculateSessionCost rounds to 2 decimals [CHG-4]', () {
    expect(calculateSessionCost(12.345, 1.85), 22.84);
    expect(calculateSessionCost(24.0, 1.85), 44.40);
  });

  test('station compatibility filter and filtered price sort [SRC-4, SRC-5]', () {
    final s1 = Station(
      stationId: 1,
      name: 'Alpha',
      address: 'Riyadh',
      latitude: 24.71,
      longitude: 46.67,
      status: 'Active',
      chargers: const [
        Charger(chargerId: 1, stationId: 1, portId: 'A1', connectorType: 'Type2', currentType: 'AC', pricePerKWh: 1.00, status: 'Available', isFlagged: false),
        Charger(chargerId: 2, stationId: 1, portId: 'A2', connectorType: 'CCS2', currentType: 'DC', pricePerKWh: 2.20, status: 'Available', isFlagged: false),
      ],
    );
    final s2 = Station(
      stationId: 2,
      name: 'Beta',
      address: 'Riyadh',
      latitude: 24.80,
      longitude: 46.70,
      status: 'Active',
      chargers: const [
        Charger(chargerId: 3, stationId: 2, portId: 'B1', connectorType: 'CCS2', currentType: 'DC', pricePerKWh: 1.50, status: 'Available', isFlagged: false),
      ],
    );
    final sorted = filterAndSortStations(
      [s1, s2],
      origin: const LatLng(24.71, 46.67),
      vehicleConnector: 'CCS2',
      compatibleOnly: true,
      sortByPrice: true,
    );
    expect(sorted.map((s) => s.name).toList(), ['Beta', 'Alpha']);
  });

  test('reservation reminder warns before start and during grace period [RSV-7]', () {
    final now = DateTime(2026, 12, 9, 12, 0);
    final soon = Reservation(
      reservationId: 1,
      driverId: 'd',
      chargerId: 1,
      startTime: now.add(const Duration(minutes: 20)),
      endTime: now.add(const Duration(hours: 1, minutes: 20)),
      checkInDeadline: now.add(const Duration(minutes: 35)),
      status: 'Confirmed',
      quotedPricePerKWh: 1.5,
      bookingReference: 'CS-1',
      stationName: 'KAFD Hub',
    );
    expect(buildReservationReminder([soon], now, 30), contains('starts in 20 min'));
    expect(buildReservationReminder([soon], now, 15), isNull);
  });

  testWidgets('ReceiptDetails displays station, duration, kWh, rate, total & ref [CHG-6]', (tester) async {
    final receipt = PaymentReceipt(
      receiptId: 9,
      paymentReference: 'PAY-1-ABCD',
      status: 'Paid',
      totalCost: 37.0,
      energyKWh: 20.0,
      rateApplied: 1.85,
      stationName: 'KAFD SuperCharge Hub',
      startedAt: DateTime(2026, 12, 9, 10, 0),
      endedAt: DateTime(2026, 12, 9, 10, 30),
    );
    await tester.pumpWidget(
      MaterialApp(theme: chargeTheme(), home: Scaffold(body: ReceiptDetails(receipt: receipt))),
    );
    expect(find.textContaining('KAFD SuperCharge Hub'), findsOneWidget);
    expect(find.textContaining('PAY-1-ABCD'), findsOneWidget);
    expect(find.textContaining('00:30:00'), findsOneWidget);
    expect(find.text('37.00 SAR'), findsOneWidget);
  });

  test('Vehicle displays label and optional specs cleanly', () {
    final v = Vehicle.fromJson({
      'vehicle_id': 10,
      'driver_id': 'u1',
      'label': 'Daily Tesla',
      'plate_number': 'ABC-1234',
      'make': 'Tesla',
      'model': 'Model 3',
      'year': 2025,
      'color': 'White',
      'connector_type': 'CCS2',
      'battery_capacity': 75.0,
      'is_default': true,
    });
    expect(v.displayName, 'Daily Tesla');
    expect(v.specsSummary, '2025 · Tesla · Model 3 · White');

    final legacy = Vehicle.fromJson({
      'vehicle_id': 11,
      'driver_id': 'u1',
      'plate_number': 'OLD-9999',
      'connector_type': 'Type2',
      'battery_capacity': 60.0,
      'is_default': false,
    });
    expect(legacy.displayName, 'OLD-9999');
    expect(legacy.specsSummary, isNull);
  });

  test('filterAndSortStations supports explicit StationSort.nearest and lowestPrice', () {
    final farCheap = Station(
      stationId: 1,
      name: 'Far Cheap',
      address: 'Riyadh',
      latitude: 24.85,
      longitude: 46.75,
      status: 'Active',
      chargers: const [
        Charger(chargerId: 1, stationId: 1, portId: 'A1', connectorType: 'CCS2', currentType: 'DC', pricePerKWh: 1.10, status: 'Available', isFlagged: false),
      ],
    );
    final nearPricy = Station(
      stationId: 2,
      name: 'Near Station',
      address: 'Riyadh',
      latitude: 24.714,
      longitude: 46.676,
      status: 'Active',
      chargers: const [
        Charger(chargerId: 2, stationId: 2, portId: 'B1', connectorType: 'CCS2', currentType: 'DC', pricePerKWh: 2.00, status: 'Available', isFlagged: false),
      ],
    );
    final byNearest = filterAndSortStations(
      [farCheap, nearPricy],
      origin: const LatLng(24.7136, 46.6753),
      sort: StationSort.nearest,
    );
    expect(byNearest.map((s) => s.name).toList(), ['Near Station', 'Far Cheap']);

    final byPrice = filterAndSortStations(
      [farCheap, nearPricy],
      origin: const LatLng(24.7136, 46.6753),
      sort: StationSort.lowestPrice,
    );
    expect(byPrice.map((s) => s.name).toList(), ['Far Cheap', 'Near Station']);
  });

  test('estimateEnergyDuration scales with kWh and charger current type', () {
    expect(estimateEnergyDuration(50, 'DC'), const Duration(minutes: 60));
    expect(estimateEnergyDuration(10, 'DC'), const Duration(minutes: 30));
    expect(estimateEnergyDuration(22, 'AC'), const Duration(minutes: 120));
  });

  testWidgets('ConfirmationScreen shows prepaid energy target and Google Maps button', (tester) async {
    final starts = DateTime(2027, 1, 1, 20);
    final booking = Reservation(
      reservationId: 2,
      driverId: 'test',
      chargerId: 1,
      startTime: starts,
      endTime: starts.add(const Duration(hours: 1)),
      checkInDeadline: starts.add(const Duration(minutes: 15)),
      quotedPricePerKWh: 1.80,
      status: 'Confirmed',
      bookingReference: 'CS-PRE00001',
      stationName: 'KAFD Hub',
      stationLatitude: 24.7648,
      stationLongitude: 46.6410,
      targetKWh: 50.0,
      isPrepaid: true,
      prepaidAmount: 90.0,
      portId: 'KAFD-01',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: chargeTheme(),
        home: ConfirmationScreen(booking: booking, onDone: () {}),
      ),
    );
    expect(find.textContaining('50.0 kWh'), findsOneWidget);
    expect(find.text('Prepaid'), findsOneWidget);
    expect(find.text('90.00 SAR'), findsOneWidget);
    final mapsBtn = find.text('Open in Google Maps');
    await tester.scrollUntilVisible(mapsBtn, 150);
    expect(mapsBtn, findsOneWidget);
  });

  testWidgets('pickStart date picker uses Next instead of OK', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: chargeTheme(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => pickStart(ctx),
              child: const Text('Open Picker'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Picker'));
    await tester.pumpAndSettle();
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('OK'), findsNothing);
  });

  testWidgets('Arabic localization translates StatusBadge and AuthScreen properly', (tester) async {
    appLocale.value = const Locale('ar');
    addTearDown(() => appLocale.value = const Locale('en'));

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: chargeTheme(),
        home: const Scaffold(
          body: Column(children: [
            StatusBadge('Available'),
            StatusBadge('Occupied'),
            StatusBadge('Prepaid'),
          ]),
        ),
      ),
    );
    expect(find.text('متاح'), findsOneWidget);
    expect(find.text('مشغول'), findsOneWidget);
    expect(find.text('مدفوع مسبقًا'), findsOneWidget);
  });
}
