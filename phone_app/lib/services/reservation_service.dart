// =============================================================================
// FILE: phone_app/lib/services/reservation_service.dart
// LAYER: Business Logic (Reservation Service -> Atomic Backend RPCs)
// USER STORIES: RSV-1 [3-high], RSV-4 [3-high], RSV-5 [2-medium], RSV-7 [1-low]
// =============================================================================
// RESPONSIBILITIES:
//   - reserveSlot(chargerId, vehicleId, start, end) -> calls `rpc_reserve_slot`
//     (atomic overlap check + saves quoted rate + returns bookingReference).
//   - cancelReservation(reservationId) -> calls `rpc_cancel_reservation`.
//   - modifyReservation(reservationId, newChargerId, newStart, newEnd) -> calls
//     `rpc_modify_reservation` (atomic swap; conflict preserves original booking).
//   - fetchActiveReservations() -> upcoming/active bookings for logged-in driver.
//   - Optional [RSV-7, 1-low]: schedule local reminder notifications before slot
//     start & before check-in grace period ends.
// =============================================================================
