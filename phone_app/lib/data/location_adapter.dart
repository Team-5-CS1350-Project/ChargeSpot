// =============================================================================
// FILE: phone_app/lib/data/location_adapter.dart
// LAYER: Infrastructure (External Integration — Maps & Geolocation Adapter)
// USER STORIES: SRC-1 [3-high], SRC-4 [2-medium] | Phase 2 Section 7.3
// =============================================================================
// RESPONSIBILITIES:
//   - Request device GPS coordinates via geolocator.
//   - Provide manual location fallback (preset districts/city picker or coordinates)
//     whenever GPS permission is denied or unavailable.
//   - Compute Haversine distance (km) from chosen location to each station.
//   - Keep station list & details fully usable even if map tiles fail to load.
// =============================================================================
