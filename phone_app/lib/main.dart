// =============================================================================
// FILE: phone_app/lib/main.dart
// LAYER: Presentation (App Startup, Auth Gate & Bottom Navigation)
// USER STORIES: S3-01 [HIGH], AUTH-1 [HIGH], NFR-7 [HIGH]
// =============================================================================
// NEXT STEPS WHEN BUILDING UI:
//   [ ] Replace placeholder Home below with Auth Gate:
//       logged out -> screens/auth_screen.dart
//       logged in Driver (Active) -> 4-tab bottom navigation:
//         1) Stations     -> screens/stations_screen.dart
//         2) Reservations -> screens/my_reservations_screen.dart
//         3) Charging     -> screens/charging_screen.dart
//         4) Profile      -> screens/profile_screen.dart (links to history_screen.dart)
//   [ ] Apply app ThemeData from screens/ui_helpers.dart.
// =============================================================================

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'data/supabase_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSupabase();
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ChargeSpot Driver',
      home: Scaffold(
        body: Center(
          child: Text('ChargeSpot Driver App — Connected to Supabase!'),
        ),
      ),
    );
  }
}
