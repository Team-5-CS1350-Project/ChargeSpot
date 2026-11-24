// =============================================================================
// FILE: phone_app/lib/services/station_service.dart
// LAYER: Business Logic (Station Discovery & Live Status Service)
// USER STORIES: SRC-1 [3-high], SRC-4 [2-medium], SRC-5 [2-medium],
//               SRC-6 [1-low], IOT-4 [1-low], NFR-4 [2-medium]
// =============================================================================
// RESPONSIBILITIES:
//   - Fetch active stations & their chargers (< 3s target per NFR-4).
//   - Filter by connector type, max price/kWh, availability, and default vehicle
//     compatibility (toggleable ON/OFF per SRC-5).
//   - Sort results by distance or price while keeping active filters [SRC-4].
//   - Stream live charger status via Supabase Realtime or short polling [IOT-4].
//   - Toggle & list favorite stations per driver account [SRC-6, 1-low].
// =============================================================================
