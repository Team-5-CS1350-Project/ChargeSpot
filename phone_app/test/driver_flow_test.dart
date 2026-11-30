import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phone_app/data/models.dart';
import 'package:phone_app/screens/auth_screen.dart';
import 'package:phone_app/screens/reserve_slot_screen.dart';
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
}
