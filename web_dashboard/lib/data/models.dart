// =============================================================================
// FILE: web_dashboard/lib/data/models.dart
// LAYER: Infrastructure / Domain Models (Phase 2 Section 8.4 Class Diagram)
// =============================================================================
// ENUMS (match backend/schema.sql exact values):
//   AccountStatus, UserRole, ConnectorType, CurrentType, StationStatus,
//   ChargerStatus, ReservationStatus, ReportType
//
// MODEL CLASSES TO DEFINE (with fromJson / toJson):
//   1. UserRecord (User/Driver/SystemAdmin: userId, fullName, email, phone, role, accountStatus)
//   2. Station (stationId, name, address, latitude, longitude, status, chargerCount, flaggedCount)
//   3. Charger & ChargerStatusEvent (chargerId, stationId, portId, connectorType, currentType,
//      pricePerKWh, status, isFlagged, flagNotes, lastHeartbeatAt)
//   4. AuditLogEntry (StationChangeLog / ChargerChangeLog: changeId, targetId, adminName,
//      changedAt, changeType, oldValue, newValue — READ-ONLY)
//   5. Report & Dashboard DTOs (Report: reportId, reportType, periodStart, periodEnd,
//      generatedAt, totalSessions, totalEnergyKWh, totalRevenue, utilizationRate,
//      reservationCount, cancellationCount; plus DashboardSummary, UtilizationRow, DailyTrendPoint)
// =============================================================================
