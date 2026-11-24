// =============================================================================
// FILE: web_dashboard/lib/screens/stations_screen.dart
// LAYER: Presentation (Screen — Stations, Chargers & Read-Only Audit History)
// USER STORIES: STN-1 [3-high], STN-6 [2-medium]
// =============================================================================
// UI RESPONSIBILITIES (2 clean tabs):
//   - Tab 1: Stations & Chargers [STN-1]
//       * Searchable table of stations + "Add / Edit / Delete Station" modal.
//       * Expanding/selecting a station shows its Chargers table (portId, connector,
//         AC/DC, pricePerKWh, live StatusBadge) + "Add / Edit / Delete Charger" modal
//         and quick status toggle.
//   - Tab 2: Audit History [STN-6]
//       * Strictly READ-ONLY table showing who, what (station/charger + old -> new
//         value), and when, filterable by station/date, newest first.
// =============================================================================
