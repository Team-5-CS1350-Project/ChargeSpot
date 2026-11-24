// =============================================================================
// FILE: web_dashboard/lib/services/analytics_report_service.dart
// LAYER: Business Logic (Dashboard KPIs, Trends & Reporting Service -> SQL RPCs)
// USER STORIES: DSH-1 [2-medium], DSH-2 [3-high], DSH-3 [2-medium],
//               RPT-1 [2-medium], RPT-2 [2-medium], RPT-3 [2-medium],
//               RPT-4 [1-low], NFR-4 [2-medium]
// =============================================================================
// RESPONSIBILITIES:
//   - fetchDashboardSummary() -> `rpc_get_dashboard_summary()` [DSH-1]
//   - fetchUtilization(start, end) -> `rpc_get_utilization()` [DSH-2, RPT-3]
//   - fetchBookingTrends(start, end) -> `rpc_get_booking_trends()` [DSH-3]
//   - generateReport(type, start, end) -> `rpc_generate_report()` [RPT-1, RPT-2]
//     (weekly/monthly totals MUST equal the sum of daily reports!)
//   - exportReport(...) -> optional CSV/PDF download matching on-screen report [RPT-4, OPTIONAL]
//   - Target response time < 3 seconds [NFR-4].
// =============================================================================
