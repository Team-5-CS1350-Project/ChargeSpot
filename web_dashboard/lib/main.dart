// =============================================================================
// FILE: web_dashboard/lib/main.dart
// LAYER: Presentation (Web Startup, SystemAdmin Role Guard & Sidebar Shell)
// USER STORIES: S3-01 [HIGH], AUTH-1 [HIGH], NFR-8 [MEDIUM]
// =============================================================================
// CHECKLIST WHEN CODING:
//   [ ] Initialize Flutter binding & Supabase using data/supabase_client.dart.
//   [ ] Strict role guard: logged out or non-admin -> screens/admin_login_screen.dart
//       (Driver or Suspended accounts must be signed out immediately!).
//   [ ] Authenticated SystemAdmin -> persistent left Sidebar shell:
//         1) Overview        -> screens/overview_screen.dart
//         2) Stations & Logs -> screens/stations_screen.dart
//         3) Faults [badge]  -> screens/faults_screen.dart
//         4) Users           -> screens/users_screen.dart
//         5) Reports         -> screens/reports_screen.dart
//   [ ] Apply dashboard ThemeData from screens/ui_helpers.dart.
// =============================================================================

import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      home: Scaffold(body: Center(child: Text('Hello World!'))),
    );
  }
}
