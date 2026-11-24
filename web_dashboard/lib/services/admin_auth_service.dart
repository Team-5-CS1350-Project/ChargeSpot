// =============================================================================
// FILE: web_dashboard/lib/services/admin_auth_service.dart
// LAYER: Business Logic (Admin Authentication Service)
// USER STORIES: AUTH-1 [3-high], AUTH-3 [2-medium]
// =============================================================================
// RESPONSIBILITIES:
//   - signIn(email, password): authenticate via Supabase Auth AND verify
//     role == SystemAdmin && accountStatus == Active (reject Driver/Suspended!).
//   - sendPasswordReset(email) [AUTH-3] & signOut().
// =============================================================================
