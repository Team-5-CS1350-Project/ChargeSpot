// =============================================================================
// FILE: phone_app/lib/data/supabase_client.dart
// LAYER: Infrastructure (App Config + Shared Supabase Client)
// USER STORIES: S3-01 [HIGH], CHG-7 [OPTIONAL], IOT-4 [OPTIONAL], NFR-1 [OPTIONAL]
// =============================================================================
// WHAT THIS FILE DOES:
//   Stores Supabase config & app constants and gives every service one shared
//   SupabaseClient instance.
//
// CHECKLIST:
//   [ ] Read SUPABASE_URL & SUPABASE_ANON_KEY via --dart-define (NEVER service_role!).
//   [ ] Store fallback manual city coordinates (e.g., Riyadh) for SRC-1.
//   [ ] Store refresh intervals: live session <= 30s [CHG-7], status poll [IOT-4].
//   [ ] Expose `SupabaseClient get supabase => Supabase.instance.client;`.
//   [ ] Optional [NFR-1]: Add Arabic locale config here only if time allows.
//
// CONNECTS TO: Used by all files in `lib/services/` and initialized in `main.dart`.
// =============================================================================
