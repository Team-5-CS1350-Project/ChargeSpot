// =============================================================================
// FILE: web_dashboard/lib/data/supabase_client.dart
// LAYER: Infrastructure (Dashboard Config + Shared Supabase Client)
// USER STORIES: S3-01 [HIGH], IOT-3 [MEDIUM]
// =============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';

/// Central configuration for ChargeSpot Admin Web Dashboard.
/// Values can be overridden at build time via `--dart-define`.
class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://scfazdesnfpormsruvmw.supabase.co',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_Ss9Iofr0DIyaYhTPopcfBQ_rI1HCqnK',
  );

  /// Fault alert refresh & stale-heartbeat threshold [IOT-3].
  static const Duration faultAlertRefreshInterval = Duration(seconds: 15);
  static const Duration staleHeartbeatThreshold = Duration(minutes: 5);
}

/// Initializes the shared Supabase client once at web startup (`main.dart`).
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
}

/// Shared Supabase client getter used by all files in `lib/services/`.
SupabaseClient get supabase => Supabase.instance.client;
