import 'dart:async';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/models.dart';
import 'data/supabase_client.dart';
import 'screens/auth_screen.dart';
import 'screens/charging_screen.dart';
import 'screens/history_screen.dart';
import 'screens/my_reservations_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stations_screen.dart';
import 'screens/ui_helpers.dart';
import 'services/auth_profile_service.dart';
import 'services/reservation_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MainApp(initialization: initSupabase()));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, required this.initialization});
  final Future<void> initialization;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Locale>(
    valueListenable: appLocale,
    builder: (context, locale, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ChargeSpot',
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: chargeTheme(),
      builder: (context, child) => Directionality(
        textDirection: locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      home: FutureBuilder<void>(
        future: initialization,
        builder: (context, snap) {
          if (snap.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    '${tr(context, 'ChargeSpot could not start.', 'تعذر تشغيل ChargeSpot.')}\n${snap.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            );
          }
          if (snap.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: Brand()));
          return const _AuthGate();
        },
      ),
    ),
  );
}

class _AuthGate extends StatefulWidget {
  const _AuthGate();
  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  final auth = AuthProfileService();
  StreamSubscription<AuthState>? subscription;
  String? userId;
  Future<UserProfile>? profile;
  bool recovering = false;

  @override
  void initState() {
    super.initState();
    userId = supabase.auth.currentUser?.id;
    if (userId != null) profile = auth.getCurrentProfile();
    subscription = supabase.auth.onAuthStateChange.listen((event) {
      final updated = event.session?.user.id;
      if (!mounted) return;
      if (event.event == AuthChangeEvent.passwordRecovery) {
        setState(() { userId = updated; recovering = true; });
      } else if (updated != userId) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() {
          userId = updated;
          profile = updated == null ? null : auth.getCurrentProfile();
          recovering = false;
        });
      }
    }, onError: (Object error) { if (mounted) notifyUser(context, error); });
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (recovering) {
      return AuthScreen(
        recovering: true,
        onRecovered: () => setState(() { recovering = false; profile = auth.getCurrentProfile(); }),
      );
    }
    if (profile == null) return const AuthScreen();
    return FutureBuilder(
      future: profile,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        final driver = snap.data;
        if (driver != null && driver.role == 'Driver' && driver.accountStatus == 'Active') {
          return _DriverShell(key: ValueKey(driver.id), driver: driver);
        }
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Brand(),
                const SizedBox(height: 16),
                Text(
                  snap.error != null
                      ? localizeError(context, snap.error!)
                      : tr(context, 'An active driver account is required.', 'يتطلب حساب سائق نشط.'),
                  textAlign: TextAlign.center,
                ),
                if (snap.hasError)
                  TextButton(
                    onPressed: () => setState(() { profile = auth.getCurrentProfile(); }),
                    child: Text(tr(context, 'Retry', 'إعادة المحاولة')),
                  ),
                TextButton(
                  onPressed: () async {
                    try {
                      await auth.signOut();
                    } catch (e) {
                      if (context.mounted) notifyUser(context, e);
                    }
                  },
                  child: Text(tr(context, 'Sign Out', 'تسجيل الخروج')),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

class _DriverShell extends StatefulWidget {
  const _DriverShell({super.key, required this.driver});
  final UserProfile driver;
  @override
  State<_DriverShell> createState() => _DriverShellState();
}

class _DriverShellState extends State<_DriverShell> {
  final auth = AuthProfileService();
  final reservations = ReservationService();
  final initialized = {0};
  int tab = 0, stationsTick = 0, chargeVersion = 0, bookingVersion = 0, profileVersion = 0;
  String? reference;
  late Future<(List<Vehicle>, List<Reservation>)> homeData = _loadHome();

  Future<(List<Vehicle>, List<Reservation>)> _loadHome() =>
      (auth.getVehicles(), reservations.getUpcomingReservations()).wait;

  void select(int value, {String? bookingReference, bool reloadCharge = false}) => setState(() {
    if (value == 0 && tab != 0) homeData = _loadHome();
    if (value == 1 && tab != 1) stationsTick++;
    if (value == 2 && (reloadCharge || tab != 2)) chargeVersion++;
    if (value == 3 && tab != 3) bookingVersion++;
    if (value == 4 && tab != 4) profileVersion++;
    if (value == 2) reference = bookingReference;
    initialized.add(value);
    tab = value;
  });

  @override
  Widget build(BuildContext context) {
    final pages = [
      _buildHome(),
      StationsScreen(refreshTick: stationsTick, onBooked: () => select(3), onWalkInStarted: () => select(2, reloadCharge: true)),
      ChargingScreen(
        key: ValueKey(chargeVersion),
        reference: reference,
        onSessionEnded: () => setState(() => stationsTick++),
      ),
      MyReservationsScreen(key: ValueKey(bookingVersion), onCheckIn: (code) => select(2, bookingReference: code)),
      ProfileScreen(key: ValueKey(profileVersion), profile: widget.driver),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: tab, children: [
          for (final (i, p) in pages.indexed) initialized.contains(i) ? p : const SizedBox.shrink(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xfffffaf5),
        selectedIndex: tab,
        onDestinationSelected: select,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home, color: orange), label: tr(context, 'Home', 'الرئيسية')),
          NavigationDestination(icon: const Icon(Icons.map_outlined), selectedIcon: const Icon(Icons.map, color: orange), label: tr(context, 'Map', 'الخريطة')),
          NavigationDestination(
            icon: CircleAvatar(radius: 22, backgroundColor: orange, foregroundColor: Colors.white, child: Icon(tab == 2 ? Icons.bolt_rounded : Icons.qr_code_scanner)),
            label: tr(context, 'Charge', 'شحن'),
          ),
          NavigationDestination(icon: const Icon(Icons.calendar_month_outlined), selectedIcon: const Icon(Icons.calendar_month, color: orange), label: tr(context, 'Bookings', 'حجوزاتي')),
          NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person, color: orange), label: tr(context, 'Profile', 'حسابي')),
        ],
      ),
    );
  }

  Widget _buildHome() => LoadView(
    future: homeData,
    onRetry: () => setState(() { homeData = _loadHome(); }),
    builder: (data) {
      final (vehicles, bookings) = data;
      final vehicle = vehicles.firstOrNull, booking = bookings.firstOrNull;
      final h = DateTime.now().hour;
      final greeting = h < 12
          ? tr(context, 'Good Morning,', 'صباح الخير،')
          : (h < 18 ? tr(context, 'Good Afternoon,', 'مساء الخير،') : tr(context, 'Good Evening,', 'مساء النور،'));
      final name = widget.driver.fullName.trim().split(RegExp(r'\s+')).first;
      return ListView(children: [
        DecoratedBox(
          decoration: const BoxDecoration(gradient: warmGradient),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 23),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(greeting, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
              Text(name.isEmpty ? tr(context, 'Driver', 'سائق') : name, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: 132,
                  child: Stack(fit: StackFit.expand, children: [
                    const ChargeHero(),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: AlignmentDirectional.centerStart,
                          end: AlignmentDirectional.centerEnd,
                          colors: const [Color(0xf04b1708), Color(0x064b1708)],
                        ),
                      ),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                          Text(tr(context, 'My Vehicle', 'مركبتي'), style: const TextStyle(color: Colors.white70)),
                          Text(
                            vehicle?.displayName ?? tr(context, 'Add a Vehicle', 'أضف مركبة'),
                            style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          if (vehicle != null) ...[
                            if (vehicle.label.trim().isNotEmpty)
                              Text(
                                [vehicle.plateNumber, if (vehicle.specsSummary != null) vehicle.specsSummary!].join(' · '),
                                style: const TextStyle(color: Colors.white, fontSize: 12.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            Text(
                              '${vehicle.connectorType} · ${vehicle.batteryCapacity.toStringAsFixed(0)} ${kwhUnit(context)}',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ],
                        ]),
                      ),
                    ),
                    Material(color: Colors.transparent, child: InkWell(onTap: () => select(4), borderRadius: BorderRadius.circular(20))),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(children: [
              _quick(Icons.location_on, tr(context, 'Find Station', 'محطة قريبة'), () => select(1)),
              _quick(Icons.event_available, tr(context, 'Reserve', 'احجز الآن'), () => select(1)),
              _quick(Icons.calendar_month, tr(context, 'My Bookings', 'حجوزاتي'), () => select(3)),
              _quick(Icons.history, tr(context, 'History', 'السجل'), () => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => const HistoryScreen()))),
            ]),
            const SizedBox(height: 22),
            Row(children: [
              Expanded(child: Text(tr(context, 'Upcoming Reservation', 'الحجز القادم'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
              TextButton(onPressed: () => select(3), child: Text(tr(context, 'View All', 'عرض الكل'))),
            ]),
            Surface(
              child: booking == null
                  ? Text(tr(context, 'No upcoming reservations.', 'لا توجد حجوزات قادمة.'))
                  : ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const StationIcon(),
                      title: Text(booking.stationName ?? tr(context, 'Charging Station', 'محطة شحن'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${localDate(context, booking.startTime)} · ${localTime(context, booking.startTime)} – ${localTime(context, booking.endTime)}'),
                      trailing: Icon(trailingChevron(context)),
                      onTap: () => select(3),
                    ),
            ),
          ]),
        ),
      ]);
    },
  );

  Widget _quick(IconData icon, String label, VoidCallback action) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Surface(
        padding: EdgeInsets.zero,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: action,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 3),
              child: Column(children: [
                Icon(icon, color: orange),
                const SizedBox(height: 8),
                FittedBox(child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}
