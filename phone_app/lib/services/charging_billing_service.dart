// =============================================================================
// FILE: phone_app/lib/services/charging_billing_service.dart
// LAYER: Business Logic (Charging Session & Simulated Billing Service)
// USER STORIES: CHG-1 [3-high], CHG-2 [3-high], CHG-3 [3-high], CHG-4 [3-high],
//               CHG-5 [3-high], CHG-6 [3-high], CHG-7 [1-low], CHG-8 [1-low]
// =============================================================================
// RESPONSIBILITIES:
//   - checkIn(bookingReference) -> calls `rpc_check_in_reservation` (rejects late/expired).
//   - startWalkIn(chargerId, vehicleId) -> calls `rpc_start_walk_in_session` [CHG-8, 1-low].
//   - watchActiveSession(sessionId) -> Realtime / timer polling <= 30s for live kWh & cost [CHG-7].
//   - stopSession(sessionId) -> calls `rpc_end_charging_session` (calculates final cost)
//     then triggers automatic simulated payment via `rpc_process_simulated_payment`.
//   - retryPayment(paymentReference, paymentMethodId) -> retries using the SAME
//     paymentReference so duplicate charges never happen [CHG-5].
//   - fetchReceipt(sessionId/paymentId) -> returns full digital receipt [CHG-6].
// =============================================================================
