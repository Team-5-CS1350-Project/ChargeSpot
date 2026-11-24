// =============================================================================
// FILE: web_dashboard/lib/screens/ui_helpers.dart
// LAYER: Presentation (Theme, Validators, Formatters & Small Reusable Widgets)
// USER STORIES: STN-1 [HIGH], DSH-1 [MEDIUM], DSH-2 [HIGH], RPT-1 [MEDIUM]
// =============================================================================
// WHAT THIS FILE DOES:
//   Keeps shared admin dashboard styles, validation rules, number formatters,
//   and small widgets in one place so all 6 admin screens stay clean and short.
//
// CHECKLIST:
//   [ ] Dashboard ThemeData + status colors (matching phone_app colors).
//   [ ] Form validators: lat (-90..90), lng (-180..180), positive pricePerKWh,
//       unique portId, valid report date range (start <= end).
//   [ ] Formatters: currency (2 decimals), kWh, percentages ("68.5%"), timestamps.
//   [ ] Small reusable widgets: KPICard (summary metric box) & StatusBadge chip.
//
// CONNECTS TO: Imported by `main.dart` and all screens in `lib/screens/`.
// =============================================================================
