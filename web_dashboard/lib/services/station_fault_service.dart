// =============================================================================
// FILE: web_dashboard/lib/services/station_fault_service.dart
// LAYER: Business Logic (Stations, Chargers, Faults & Read-Only Audit Service)
// USER STORIES: STN-1 [3-high], STN-6 [2-medium], IOT-3 [2-medium], DSH-5 [2-medium]
// =============================================================================
// RESPONSIBILITIES:
//   - Stations & Chargers CRUD [STN-1]: create/update/delete stations and
//     chargers (portId, connectorType, currentType, pricePerKWh, status).
//     Saved changes immediately appear in Driver search (SRC-1).
//   - Audit History [STN-6]: fetch read-only station_change_logs &
//     charger_change_logs (who, what, old/new value, when).
//   - Fault Alerts & Flagged Chargers [IOT-3, DSH-5]: watch flagged/OutOfService
//     chargers via Realtime, filter by station, update maintenance notes, and
//     return repaired chargers to `Available`.
// =============================================================================
