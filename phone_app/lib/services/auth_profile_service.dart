// =============================================================================
// FILE: phone_app/lib/services/auth_profile_service.dart
// LAYER: Business Logic (Account, Vehicle, PaymentMethod & History Service)
// USER STORIES: AUTH-1 [3-high], AUTH-3 [2-medium], DRV-1 [3-high],
//               DRV-3 [2-medium], DRV-4 [1-low]
// =============================================================================
// RESPONSIBILITIES:
//   - Auth: registerDriver(), signIn() (verify role == Driver & accountStatus == Active),
//     sendPasswordReset() [AUTH-3], signOut(), deactivateAccount() (block if active
//     reservations exist [DRV-4]).
//   - Vehicles [DRV-1]: list/add/update/delete driver vehicles & set default vehicle.
//   - Payment Methods [DRV-1]: list/add/delete saved simulated payment tokens & set default.
//   - History [DRV-3]: fetch past reservations & charging sessions with receipts, newest first.
// =============================================================================
