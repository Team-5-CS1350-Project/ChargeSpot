// =============================================================================
// FILE: web_dashboard/lib/data/models.dart (Simplified)
// LAYER: Infrastructure / Domain Models (Phase 2 Section 8.4)
// NOTE: Status/connector/report fields use exact SQL strings ('Active', 'CCS2', 'Daily', etc.)
// =============================================================================

const kConnectors = ['Type2', 'CCS2', 'CHAdeMO', 'GBT'];
const kCurrentTypes = ['AC', 'DC'];
const kChargerStatuses = ['Available', 'Reserved', 'Occupied', 'OutOfService'];
const kStationStatuses = ['Active', 'Inactive', 'Maintenance'];
const kReportTypes = ['Daily', 'Weekly', 'Monthly'];

class UserRecord {
  final String id, fullName, email, role, accountStatus;
  final String? phone;
  final DateTime createdAt;
  const UserRecord({required this.id, required this.fullName, required this.email, this.phone, required this.role, required this.accountStatus, required this.createdAt});

  factory UserRecord.fromJson(Map<String, dynamic> j) => UserRecord(
    id: j['id'], fullName: j['full_name'] ?? '', email: j['email'] ?? '',
    phone: j['phone'], role: j['role'] ?? 'Driver', accountStatus: j['account_status'] ?? 'Active',
    createdAt: DateTime.parse(j['created_at']),
  );
}

class Charger {
  final int chargerId, stationId;
  final String portId, connectorType, currentType, status;
  final String? stationName, flagNotes;
  final double pricePerKWh;
  final bool isFlagged;
  final DateTime? lastHeartbeatAt;
  const Charger({required this.chargerId, required this.stationId, this.stationName, required this.portId, required this.connectorType, required this.currentType, required this.pricePerKWh, required this.status, required this.isFlagged, this.flagNotes, this.lastHeartbeatAt});

  bool isStale(Duration threshold) =>
      status == 'Occupied' &&
      lastHeartbeatAt != null &&
      DateTime.now().difference(lastHeartbeatAt!) > threshold;

  factory Charger.fromJson(Map<String, dynamic> j) => Charger(
    chargerId: (j['charger_id'] as num).toInt(), stationId: (j['station_id'] as num).toInt(),
    stationName: j['stations']?['name'], portId: j['port_id'],
    connectorType: j['connector_type'], currentType: j['current_type'],
    pricePerKWh: (j['price_per_kwh'] as num).toDouble(), status: j['status'] ?? 'Available',
    isFlagged: j['is_flagged'] ?? false, flagNotes: j['flag_notes'],
    lastHeartbeatAt: j['last_heartbeat_at'] != null ? DateTime.parse(j['last_heartbeat_at']) : null,
  );
}

class Station {
  final int stationId;
  final String name, address, status;
  final double latitude, longitude;
  final List<Charger> chargers;
  const Station({required this.stationId, required this.name, required this.address, required this.latitude, required this.longitude, required this.status, this.chargers = const []});

  int get flaggedCount => chargers.where((c) => c.isFlagged || c.status == 'OutOfService').length;

  factory Station.fromJson(Map<String, dynamic> j) => Station(
    stationId: (j['station_id'] as num).toInt(), name: j['name'], address: j['address'],
    latitude: (j['latitude'] as num).toDouble(), longitude: (j['longitude'] as num).toDouble(),
    status: j['status'] ?? 'Active',
    chargers: ((j['chargers'] as List?) ?? const []).map((c) => Charger.fromJson(c)).toList(),
  );
}

class AuditLogEntry {
  final int changeId;
  final String entityType, changeType;
  final int? targetId;
  final String? adminId, adminLabel, oldValue, newValue;
  final DateTime changedAt;
  const AuditLogEntry({required this.changeId, required this.entityType, this.targetId, this.adminId, this.adminLabel, required this.changedAt, required this.changeType, this.oldValue, this.newValue});

  factory AuditLogEntry.fromJson(Map<String, dynamic> j, String entityType, {Map<String, String> names = const {}}) => AuditLogEntry(
    changeId: (j['change_id'] as num).toInt(), entityType: entityType,
    targetId: ((j['station_id'] ?? j['charger_id']) as num?)?.toInt(),
    adminId: j['admin_id'],
    adminLabel: names[j['admin_id']] ?? j['admin_id'],
    changedAt: DateTime.parse(j['changed_at']),
    changeType: j['change_type'], oldValue: j['old_value'], newValue: j['new_value'],
  );
}

class UserStatusAuditEntry {
  final int auditId;
  final String? targetLabel, adminLabel, oldStatus;
  final String newStatus;
  final DateTime changedAt;
  const UserStatusAuditEntry({required this.auditId, this.targetLabel, this.adminLabel, this.oldStatus, required this.newStatus, required this.changedAt});

  factory UserStatusAuditEntry.fromJson(Map<String, dynamic> j, {Map<String, String> names = const {}}) => UserStatusAuditEntry(
    auditId: (j['audit_id'] as num).toInt(),
    targetLabel: names[j['target_id']] ?? j['target_id'],
    adminLabel: names[j['admin_id']] ?? j['admin_id'],
    oldStatus: j['old_status'],
    newStatus: j['new_status'],
    changedAt: DateTime.parse(j['changed_at']),
  );
}

class DashboardSummary {
  final int activeStations, sessionsToday, flaggedChargers, totalDrivers;
  final double revenueToday;
  const DashboardSummary({required this.activeStations, required this.sessionsToday, required this.revenueToday, required this.flaggedChargers, required this.totalDrivers});
}

class UtilizationItem {
  final int id, totalSessions;
  final String label;
  final double occupancyPercent;
  const UtilizationItem({required this.id, required this.label, required this.totalSessions, required this.occupancyPercent});
}

class DailyTrendPoint {
  final DateTime day;
  final int bookings, cancellations, noShows;
  const DailyTrendPoint({required this.day, required this.bookings, required this.cancellations, required this.noShows});
}

class DailyReportRow {
  final DateTime day;
  final int sessions, reservations, cancellations;
  final double energyKWh, revenue;
  const DailyReportRow({required this.day, required this.sessions, required this.energyKWh, required this.revenue, required this.reservations, required this.cancellations});
}

class UsageReport {
  final String reportType;
  final DateTime periodStart, periodEnd, generatedAt;
  final int totalSessions, reservationCount, cancellationCount;
  final double totalEnergyKWh, totalRevenue, utilizationRate;
  final List<DailyReportRow> dailyBreakdown;
  const UsageReport({required this.reportType, required this.periodStart, required this.periodEnd, required this.generatedAt, required this.totalSessions, required this.totalEnergyKWh, required this.totalRevenue, required this.utilizationRate, required this.reservationCount, required this.cancellationCount, required this.dailyBreakdown});
}
