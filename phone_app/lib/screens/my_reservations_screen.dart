// =============================================================================
// FILE: phone_app/lib/screens/my_reservations_screen.dart
// LAYER: Presentation (Screen)
// USER STORIES: RSV-4 [3-high], RSV-5 [2-medium], CHG-1 [3-high]
// =============================================================================
// UI RESPONSIBILITIES:
//   - List driver's upcoming & active reservations with StatusBadge & countdown.
//   - Per-booking actions:
//       * "Check In" (when within allowed window -> ChargingScreen) [CHG-1]
//       * "Modify" (bottom sheet/dialog picking new time/charger atomically) [RSV-5]
//       * "Cancel" (confirmation dialog -> releases slot immediately) [RSV-4]
//       * "Show QR" (booking reference modal)
// =============================================================================
