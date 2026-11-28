// =============================================================================
// FILE: web_dashboard/lib/services/analytics_report_service.dart
// LAYER: Business Logic (Dashboard KPIs, Utilization, Trends & Reports)
// USER STORIES: DSH-1 [MEDIUM], DSH-2 [HIGH], DSH-3 [MEDIUM],
//               RPT-1 [MEDIUM], RPT-2 [MEDIUM], RPT-3 [MEDIUM], RPT-4 [OPTIONAL]
// =============================================================================
// TODO — Dashboard Analytics & Reporting:
//   Use `supabase` from `../data/supabase_client.dart` and the ready-made DTOs
//   from `../data/models.dart` (`DashboardSummary`, `UtilizationItem`,
//   `DailyTrendPoint`, `DailyReportRow`, `UsageReport`).
//
//   Methods to implement:
//   [ ] getDashboardSummary() -> Future<DashboardSummary> [DSH-1]
//       Query active stations, sessions started today, paid revenue today,
//       flagged chargers, and total drivers.
//   [ ] getUtilization(DateTime start, DateTime end) -> byStation & byCharger [DSH-2, RPT-3]
//       Calculate occupancy % per station & per charger from `charging_sessions`,
//       sorted highest-to-lowest.
//   [ ] getBookingTrends(DateTime start, DateTime end) -> List<DailyTrendPoint> [DSH-3]
//       Group `reservations` by day: total bookings, Cancelled, and Expired no-shows.
//   [ ] generateReport(reportType, start, end, {saveSnapshot}) -> UsageReport [RPT-1, RPT-2]
//       Build daily breakdown rows first, then sum them so weekly/monthly totals
//       always match the daily reports. Optionally insert into `reports` table.
//   [ ] exportReportToCsv(UsageReport report) -> String [RPT-4, OPTIONAL]
//       Format the report rows into CSV matching the on-screen table.
// =============================================================================
