// =============================================================================
// FILE: phone_app/lib/screens/charging_screen.dart
// LAYER: Presentation (Screen — Check-in -> Live Session -> Digital Receipt)
// USER STORIES: CHG-1 [3-high], CHG-2 [3-high], CHG-3 [3-high], CHG-4 [3-high],
//               CHG-5 [3-high], CHG-6 [3-high], CHG-7 [1-low], CHG-8 [1-low]
// =============================================================================
// UI RESPONSIBILITIES (3 clean states in one screen):
//   1. Check-In State [CHG-1, RSV-6]: Enter/scan booking reference (or pick eligible
//      reservation) to begin charging; clearly reject expired no-shows.
//   2. Live Session State [CHG-2, CHG-3, CHG-7]: Display live energy (kWh), elapsed
//      time, running cost (at recorded rate), auto-refreshing <= 30s, + "Stop Charging".
//   3. Receipt & Payment State [CHG-5, CHG-6]: Show digital receipt (station, duration,
//      kWh, rate, total cost, paymentReference). If simulated payment failed, show
//      "Retry Payment" button reusing the SAME paymentReference!
// =============================================================================
