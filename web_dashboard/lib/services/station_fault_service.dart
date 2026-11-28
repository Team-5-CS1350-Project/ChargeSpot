// =============================================================================
// FILE: web_dashboard/lib/services/station_fault_service.dart
// LAYER: Business Logic (Stations/Chargers CRUD, Fault Alerts & Audit History)
// USER STORIES: STN-1 [HIGH], STN-6 [MEDIUM], IOT-3 [MEDIUM], DSH-5 [MEDIUM]
// =============================================================================
// TODO — Stations, Chargers, Faults & Audit History:
//   Use `supabase` from `../data/supabase_client.dart` and `Station`, `Charger`,
//   `AuditLogEntry` from `../data/models.dart`.
//
//   Methods to implement:
//   [ ] getStations() -> Future<List<Station>> [STN-1]
//       Query `stations` joined with `chargers(*)`, ordered by `station_id`.
//   [ ] saveStation({stationId?, name, address, lat, lng, status}) [STN-1]
//       Insert new station or update existing station.
//   [ ] deleteStation(int id) [STN-1]
//   [ ] saveCharger({chargerId?, stationId, portId, connector, currentType, price, status}) [STN-1]
//       Insert new charger or update existing charger.
//   [ ] deleteCharger(int id) [STN-1]
//   [ ] getFlaggedChargers({int? stationId}) -> Future<List<Charger>> [IOT-3, DSH-5]
//       Query `chargers` where `is_flagged = true` OR `status = 'OutOfService'`.
//   [ ] watchFlaggedChargers() -> Stream<List<Charger>> [IOT-3]
//       Realtime stream on `chargers` filtered for flagged / OutOfService ports.
//   [ ] updateFaultStatus(chargerId, {status, isFlagged, notes}) & returnToService(chargerId) [DSH-5]
//   [ ] getAuditHistory() -> Future<List<AuditLogEntry>> [STN-6]
//       Read-only fetch from `station_change_logs` & `charger_change_logs`, newest first.
// =============================================================================
