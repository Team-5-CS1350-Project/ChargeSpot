// =============================================================================
// FILE: phone_app/lib/data/supabase_client.dart
// LAYER: Infrastructure (App Config + Shared Supabase Client)
// USER STORIES: S3-01 [HIGH], CHG-7 [OPTIONAL], IOT-4 [OPTIONAL], NFR-1 [OPTIONAL]
// =============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';

/// Central configuration for ChargeSpot Driver Mobile App.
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

  /// Fallback manual location (Riyadh) when GPS permission is denied [SRC-1].
  static const double defaultLatitude = 24.7136;
  static const double defaultLongitude = 46.6753;

  /// Refresh intervals: live charging <= 30s [CHG-7], availability polling [IOT-4].
  static const Duration liveSessionRefreshInterval = Duration(seconds: 15);
  static const Duration chargerStatusPollInterval = Duration(seconds: 10);

  /// Check-in grace period shown in UI countdowns [RSV-6].
  static const Duration checkInGracePeriod = Duration(minutes: 15);

  // Optional [NFR-1]: Add Arabic localization toggle here if time allows.
}

/// Initializes the shared Supabase client once at app startup (`main.dart`).
Future<void> initSupabase() async {
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabasePublishableKey,
  );
}

/// Shared Supabase client getter used by all files in `lib/services/`.
SupabaseClient get supabase => Supabase.instance.client;
