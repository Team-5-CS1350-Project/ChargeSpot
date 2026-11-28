// =============================================================================
// FILE: web_dashboard/lib/services/user_admin_service.dart
// LAYER: Business Logic (User Account Management)
// USER STORIES: DSH-4 [HIGH]
// =============================================================================
// TODO — User Account Management:
//   Use `supabase` from `../data/supabase_client.dart` and `UserRecord` from
//   `../data/models.dart`.
//
//   Methods to implement:
//   [ ] searchDrivers({String query = '', String? status}) -> Future<List<UserRecord>> [DSH-4]
//       Query `users` where `role = 'Driver'`, filter by `account_status` and
//       match `query` against `full_name`, `email`, or `phone`.
//   [ ] suspendDriver(String userId) [DSH-4]
//       Update `users.account_status = 'Suspended'` (audit log trigger runs automatically).
//   [ ] reactivateDriver(String userId) [DSH-4]
//       Update `users.account_status = 'Active'` (audit log trigger runs automatically).
// =============================================================================
