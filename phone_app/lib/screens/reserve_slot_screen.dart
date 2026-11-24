// =============================================================================
// FILE: phone_app/lib/screens/reserve_slot_screen.dart
// LAYER: Presentation (Steps 2–5 of <= 5-Step Booking Flow [NFR-7])
// USER STORIES: RSV-1 [HIGH], NFR-7 [HIGH], SRC-6 [OPTIONAL], CHG-8 [OPTIONAL]
// =============================================================================
// WHAT THIS FILE DOES:
//   Shows the chosen station's details & live chargers, lets the driver pick a
//   compatible charger + time window, reviews the quoted rate, and shows the
//   Booking Confirmation + QR code on success (Phase 2 Sequence Diagram Sec 8.3).
//
// CHECKLIST:
//   [ ] Header: station name, address, distance, status, Favorite toggle [SRC-6].
//   [ ] Live charger list (portId, connector, AC/DC, price/kWh, StatusBadge);
//       disable OutOfService chargers.
//   [ ] Slot picker: select vehicle (defaults to driver's default vehicle),
//       start time & duration/end time.
//   [ ] Review card: clearly display QUOTED price/kWh and check-in grace period.
//   [ ] "Confirm Reservation" -> calls `reservation_service.reserveSlot()`.
//         * On overlap conflict -> show clear error to pick another slot/charger.
//         * On success -> show Booking Confirmation view with bookingReference,
//           QR code, and check-in deadline.
//   [ ] Optional [CHG-8]: "Start Now (Walk-In)" button if charger is Available.
//
// CONNECTS TO: `services/reservation_service.dart`, `services/station_service.dart`.
// =============================================================================
