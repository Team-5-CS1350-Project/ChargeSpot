import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'data/models.dart';
import 'data/supabase_client.dart';
import 'screens/admin_login_screen.dart';
import 'screens/faults_screen.dart';
import 'screens/overview_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/stations_screen.dart';
import 'screens/ui_helpers.dart';
import 'screens/users_screen.dart';
import 'services/admin_auth_service.dart';
import 'services/station_fault_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSupabase();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'ChargeSpot Admin Dashboard',
    theme: dashboardTheme(),
    home: const _AdminAuthGate(),
  );
}

class _AdminAuthGate extends StatefulWidget {
  const _AdminAuthGate();

  @override
  State<_AdminAuthGate> createState() => _AdminAuthGateState();
}

class _AdminAuthGateState extends State<_AdminAuthGate> {
  final _auth = AdminAuthService();
  StreamSubscription<AuthState>? _sub;
  late Future<UserRecord?> _admin = _check();
  bool _recovering = false;

  @override
  void initState() {
    super.initState();
    _sub = supabase.auth.onAuthStateChange.listen((state) {
      if (!mounted) return;
      if (state.event == AuthChangeEvent.passwordRecovery) {
        setState(() => _recovering = true);
      } else {
        setState(() {
          _recovering = false;
          _admin = _check();
        });
      }
    });
  }

  Future<UserRecord?> _check() async {
    if (supabase.auth.currentUser == null) return null;
    final admin = await _auth.getCurrentAdmin();
    if (admin == null) await _auth.signOut();
    return admin;
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_recovering) {
      return AdminLoginScreen(
        recovering: true,
        onSignedIn: () => setState(() {
          _recovering = false;
          _admin = _check();
        }),
      );
    }
    return FutureBuilder<UserRecord?>(
      future: _admin,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 48, color: kOrange),
                    const SizedBox(height: 12),
                    Text(
                      'Could not verify admin session: ${snap.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => setState(() {
                        _admin = _check();
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final admin = snap.data;
        if (admin == null) {
          return AdminLoginScreen(onSignedIn: () => setState(() { _admin = _check(); }));
        }
        return _AdminShell(admin: admin);
      },
    );
  }
}

class _AdminShell extends StatefulWidget {
  const _AdminShell({required this.admin});
  final UserRecord admin;

  @override
  State<_AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<_AdminShell> {
  final _auth = AdminAuthService();
  final _faults = StationFaultService().watchFlaggedChargers();
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final extended = MediaQuery.sizeOf(context).width >= 1000;
    final page = switch (_index) {
      0 => OverviewScreen(onOpenFaults: () => setState(() => _index = 2)),
      1 => const StationsScreen(),
      2 => const FaultsScreen(),
      3 => const UsersScreen(),
      _ => const ReportsScreen(),
    };

    return Scaffold(
      body: Row(children: [
        StreamBuilder<List<Charger>>(
          stream: _faults,
          builder: (context, snap) {
            final faults = snap.data?.length ?? 0;
            return NavigationRail(
              extended: extended,
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Column(children: [
                  const Icon(Icons.electric_bolt_rounded, color: kOrange, size: 30),
                  if (extended) ...[
                    const Text('ChargeSpot Admin', style: TextStyle(fontWeight: FontWeight.w900, color: kEspresso)),
                    Text(widget.admin.fullName, style: const TextStyle(fontSize: 12)),
                  ],
                ]),
              ),
              trailing: IconButton(tooltip: 'Sign Out', onPressed: _auth.signOut, icon: const Icon(Icons.logout)),
              destinations: [
                const NavigationRailDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: Text('Overview')),
                const NavigationRailDestination(icon: Icon(Icons.ev_station_outlined), selectedIcon: Icon(Icons.ev_station), label: Text('Stations & Logs')),
                NavigationRailDestination(
                  icon: Badge(isLabelVisible: faults > 0, label: Text('$faults'), child: const Icon(Icons.warning_amber_outlined)),
                  selectedIcon: Badge(isLabelVisible: faults > 0, label: Text('$faults'), child: const Icon(Icons.warning_amber_rounded)),
                  label: const Text('Faults'),
                ),
                const NavigationRailDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: Text('Users')),
                const NavigationRailDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: Text('Reports')),
              ],
            );
          },
        ),
        const VerticalDivider(width: 1),
        Expanded(child: page),
      ]),
    );
  }
}
