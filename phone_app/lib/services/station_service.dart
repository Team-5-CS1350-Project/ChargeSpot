// =============================================================================
// FILE: phone_app/lib/services/station_service.dart
// LAYER: Business Logic (Station Search, Filters, Compatibility, Sort & Live Status)
// USER STORIES: SRC-1 [HIGH], SRC-4 [MEDIUM], SRC-5 [MEDIUM],
//               SRC-6 [OPTIONAL], IOT-4 [OPTIONAL], NFR-4 [MEDIUM]
// =============================================================================
// TODO — Station Discovery & Live Availability:
//   Use `supabase` from `../data/supabase_client.dart`, `Station` & `Charger`
//   from `../data/models.dart`, and `LocationAdapter` from `../data/location_adapter.dart`.
//
//   Methods to implement:
//   [ ] searchStations({userLat, userLng, connectorFilter?, defaultVehicleConnector?,
//       compatibilityOnly = true, maxPrice?, availableOnly = false,
//       favoritesOnly = false, sortByPrice = false}) -> Future<List<Station>>
//       - Query active `stations` joined with `chargers(*)` and driver's `favorite_stations`.
//       - Compute `distanceKm` from chosen GPS or manual location [SRC-1].
//       - Filter chargers by compatibility toggle [SRC-5], connector, maxPrice,
//         availability, and favorites [SRC-6].
//       - Sort by distance or lowest price while keeping active filters [SRC-4].
//   [ ] watchStationChargers(int stationId) -> Stream<List<Charger>> [IOT-4]
//       - Realtime stream on `chargers` for live status updates without refresh.
//   [ ] toggleFavorite(int stationId) -> Future<bool> [SRC-6]
//       - Insert or delete from `favorite_stations` for the logged-in driver.
// =============================================================================
