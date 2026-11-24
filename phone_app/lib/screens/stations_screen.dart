// =============================================================================
// FILE: phone_app/lib/screens/stations_screen.dart
// LAYER: Presentation (Step 1 of <= 5-Step Booking Flow [NFR-7])
// USER STORIES: SRC-1 [HIGH], SRC-4 [MEDIUM], SRC-5 [MEDIUM],
//               SRC-6 [OPTIONAL], IOT-4 [OPTIONAL]
// =============================================================================
// WHAT THIS FILE DOES:
//   Main discovery screen where drivers find nearby stations, filter & sort
//   results, and tap a station to view chargers and book.
//
// CHECKLIST:
//   [ ] Show GPS location bar + "Choose Location Manually" button if GPS denied [SRC-1].
//   [ ] Toggle between List View and Map View (List works even if map fails!).
//   [ ] Filter sheet/chips:
//         * "Compatible with my default vehicle" switch (ON by default) [SRC-5]
//         * Connector type, max price/kWh, "Available now only" [SRC-1]
//         * "Favorites only" filter [SRC-6, OPTIONAL]
//   [ ] Sort dropdown: Closest Distance / Lowest Price (works with filters) [SRC-4].
//   [ ] Show live available charger count per station [IOT-4, OPTIONAL].
//   [ ] Tapping a station opens `reserve_slot_screen.dart`.
//
// CONNECTS TO: `services/station_service.dart`, `data/location_adapter.dart`.
// =============================================================================
