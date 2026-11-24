// =============================================================================
// FILE: web_dashboard/lib/data/supabase_client.dart
// LAYER: Infrastructure (Dashboard Config + Shared Supabase Client)
// USER STORIES: S3-01 [HIGH], IOT-3 [MEDIUM]
// =============================================================================
// WHAT THIS FILE DOES:
//   Stores Supabase config & fault-alert refresh settings and gives every admin
//   service one shared SupabaseClient instance.
//
// CHECKLIST:
//   [ ] Read SUPABASE_URL & SUPABASE_ANON_KEY via --dart-define (NEVER service_role!).
//   [ ] Store fault-alert polling / Realtime & stale-heartbeat threshold constants.
//   [ ] Expose `SupabaseClient get supabase => Supabase.instance.client;`.
//
// CONNECTS TO: Used by all files in `lib/services/` and initialized in `main.dart`.
// =============================================================================
