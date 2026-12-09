import 'dart:async';
import 'package:flutter/material.dart';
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
  final initialization = initSupabase();
  runApp(MainApp(initialization: initialization));
}

class MainApp extends StatelessWidget {
  const MainApp({super.key, required this.initialization});
  final Future<void> initialization;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ChargeSpot Driver',
    theme: chargeTheme(),
    home: FutureBuilder<void>(
      future: initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'ChargeSpot could not start.\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: Brand()));
        }
        return const _AuthGate();
      },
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
    subscription = supabase.auth.onAuthStateChange.listen(
      (event) {
        final updated = event.session?.user.id;
        if (!mounted) return;
        if (event.event == AuthChangeEvent.passwordRecovery) {
          setState(() {
            userId = updated;
            recovering = true;
          });
        } else if (updated != userId) {
          // Close any driver-only routes when the authenticated account changes.
          Navigator.of(context).popUntil((route) => route.isFirst);
          setState(() {
            userId = updated;
            profile = updated == null ? null : auth.getCurrentProfile();
            recovering = false;
          });
        }
      },
      onError: (Object error) {
        if (mounted) notifyUser(context, error);
      },
    );
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  void reloadProfile() => setState(() => profile = auth.getCurrentProfile());

  Future<void> signOut() async {
    try {
      await auth.signOut();
    } catch (error) {
      if (mounted) notifyUser(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (recovering) {
      return AuthScreen(
        recovering: true,
        onRecovered: () => setState(() {
          recovering = false;
          profile = auth.getCurrentProfile();
        }),
      );
    }
    if (profile == null) return const AuthScreen();
    return FutureBuilder(
      future: profile,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final driver = snapshot.data;
        if (driver != null &&
            driver.role == 'Driver' &&
            driver.accountStatus == 'Active') {
          return _DriverShell(key: ValueKey(driver.id), driver: driver);
        }
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Brand(),
                  const SizedBox(height: 16),
                  Text(
                    snapshot.error?.toString() ??
                        'An active driver account is required.',
                    textAlign: TextAlign.center,
                  ),
                  if (snapshot.hasError)
                    TextButton(
                      onPressed: reloadProfile,
                      child: const Text('Retry'),
                    ),
                  TextButton(onPressed: signOut, child: const Text('Sign Out')),
                ],
              ),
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
  int tab = 0;
  String? reference;
  final initialized = {0};
  final auth = AuthProfileService();
  final reservations = ReservationService();
  late Future<(List<Vehicle>, List<Reservation>)> homeData = loadHome();
  int bookingVersion = 0;
  int profileVersion = 0;

  Future<(List<Vehicle>, List<Reservation>)> loadHome() =>
      (auth.getVehicles(), reservations.getUpcomingReservations()).wait;

  void select(int value, {String? bookingReference}) => setState(() {
    if (value == 0 && tab != 0) homeData = loadHome();
    if (value == 3 && tab != 3) bookingVersion++;
    if (value == 4 && tab != 4) profileVersion++;
    if (value == 2) reference = bookingReference;
    initialized.add(value);
    tab = value;
  });

  void history() => Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => const HistoryScreen()),
  );

  @override
  Widget build(BuildContext context) {
    final pages = [
      buildHome(),
      StationsScreen(onBooked: () => select(3)),
      ChargingScreen(reference: reference),
      MyReservationsScreen(
        key: ValueKey(bookingVersion),
        onCheckIn: (code) => select(2, bookingReference: code),
      ),
      ProfileScreen(key: ValueKey(profileVersion), profile: widget.driver),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: tab,
          children: [
            for (final (index, page) in pages.indexed)
              initialized.contains(index) ? page : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xfffffaf5),
        selectedIndex: tab,
        onDestinationSelected: select,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: orange),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map, color: orange),
            label: 'Map',
          ),
          NavigationDestination(
            icon: CircleAvatar(
              radius: 22,
              backgroundColor: orange,
              foregroundColor: Colors.white,
              child: Icon(
                tab == 2 ? Icons.bolt_rounded : Icons.qr_code_scanner,
              ),
            ),
            label: 'Charge',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month, color: orange),
            label: 'Bookings',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: orange),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget buildHome() => LoadView(
    future: homeData,
    onRetry: () => setState(() => homeData = loadHome()),
    builder: (data) {
      final (vehicles, bookings) = data;
      final vehicle = vehicles.firstOrNull;
      final booking = bookings.firstOrNull;
      final hour = DateTime.now().hour;
      final greeting = hour < 12
          ? 'Good Morning'
          : hour < 18
          ? 'Good Afternoon'
          : 'Good Evening';
      final name = widget.driver.fullName.trim().split(RegExp(r'\s+')).first;
      return ListView(
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(gradient: warmGradient),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '$greeting,',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    name.isEmpty ? 'Driver' : name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: 124,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ChargeHero(),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xf04b1708), Color(0x064b1708)],
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'My Vehicle',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  Text(
                                    vehicle?.plateNumber ?? 'Add a Vehicle',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (vehicle != null)
                                    Text(
                                      '${vehicle.connectorType} · ${vehicle.batteryCapacity.toStringAsFixed(0)} kWh',
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => select(4),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    quick(Icons.location_on, 'Find Station', () => select(1)),
                    quick(Icons.event_available, 'Reserve', () => select(1)),
                    quick(Icons.calendar_month, 'My Bookings', () => select(3)),
                    quick(Icons.history, 'History', history),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Upcoming Reservation',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => select(3),
                      child: const Text('View All'),
                    ),
                  ],
                ),
                Surface(
                  child: booking == null
                      ? const Text('No upcoming reservations.')
                      : ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const StationIcon(),
                          title: Text(
                            booking.stationName ?? 'Charging Station',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${localDate(context, booking.startTime)} · '
                            '${localTime(context, booking.startTime)} – ${localTime(context, booking.endTime)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => select(3),
                        ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget quick(IconData icon, String label, VoidCallback action) => Expanded(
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
              child: Column(
                children: [
                  Icon(icon, color: orange),
                  const SizedBox(height: 8),
                  FittedBox(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
