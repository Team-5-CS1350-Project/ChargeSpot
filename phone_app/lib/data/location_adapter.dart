// =============================================================================
// FILE: phone_app/lib/data/location_adapter.dart
// LAYER: Infrastructure (Maps & Geolocation Adapter with Manual Fallback)
// USER STORIES: SRC-1 [HIGH], SRC-4 [MEDIUM] | Phase 2 Section 7.3
// =============================================================================
// TODO — Location & Distance Helpers:
//   [ ] Define a `GeoPoint(label, lat, lng)` model and a list of preset Riyadh
//       manual locations (Riyadh Center, Imam University, KAFD, Al Olaya, DQ)
//       for when GPS permission is denied [SRC-1].
//   [ ] Implement `distanceKm(lat1, lng1, lat2, lng2)` using the Haversine
//       formula (`dart:math`) so stations can be sorted by distance [SRC-4].
// =============================================================================
