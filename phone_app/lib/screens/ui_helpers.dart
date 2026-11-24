// =============================================================================
// FILE: phone_app/lib/screens/ui_helpers.dart
// LAYER: Presentation (Theme, Validators, Formatters & Small Reusable Widgets)
// USER STORIES: NFR-7 [HIGH], CHG-4 [HIGH], CHG-6 [HIGH]
// =============================================================================
// WHAT THIS FILE DOES:
//   Keeps shared visual styles and helper functions in one place so all driver
//   screens look consistent and stay short.
//
// CHECKLIST:
//   [ ] App ThemeData + status colors (Available=green, Reserved=blue,
//       Occupied=orange, OutOfService=red).
//   [ ] Form validators: email, password, phone, plateNumber, batteryCapacity > 0,
//       and valid reservation time window (start < end, not in the past).
//   [ ] Formatters: currency rounded to 2 decimals, kWh, km distance, date/time.
//   [ ] Small reusable widgets: StatusBadge chip & Loading/Empty/Error view with Retry.
//
// CONNECTS TO: Imported by `main.dart` and all screens in `lib/screens/`.
// =============================================================================
