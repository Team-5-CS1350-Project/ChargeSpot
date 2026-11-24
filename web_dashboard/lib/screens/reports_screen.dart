// =============================================================================
// FILE: web_dashboard/lib/screens/reports_screen.dart
// LAYER: Presentation (Screen — Usage/Revenue Reports + Utilization Analysis)
// USER STORIES: RPT-1 [2-medium], RPT-2 [2-medium], RPT-3 [2-medium], RPT-4 [1-low]
// =============================================================================
// UI RESPONSIBILITIES (2 clean tabs):
//   - Tab 1: Usage & Revenue Reports [RPT-1, RPT-2, RPT-4]
//       * Selector: Daily | Weekly | Monthly + Date / Date-Range picker.
//       * KPIs (Sessions, Total kWh, Total Revenue, Reservations, Cancellations)
//         + daily breakdown table proving weekly/monthly totals match daily sums.
//       * Optional "Export CSV" / "Export PDF" buttons [RPT-4, 1-low].
//   - Tab 2: Utilization Analysis [RPT-3]
//       * Selectable period + toggle between Station Ranking and Charger Ranking
//         sorted by occupancy % to support maintenance & expansion decisions.
// =============================================================================
