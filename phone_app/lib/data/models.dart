// =============================================================================
// FILE: phone_app/lib/data/models.dart (Simplified)
// LAYER: Infrastructure / Domain Models (Phase 2 Section 8.4)
// NOTE: Status/connector fields use exact SQL strings ('CCS2', 'Available', etc.)
// =============================================================================

const kConnectors = ['Type2', 'CCS2', 'CHAdeMO', 'GBT'];

class UserProfile {
  final String id, fullName, email, role, accountStatus;
  final String? phone;
  const UserProfile({required this.id, required this.fullName, required this.email, this.phone, required this.role, required this.accountStatus});

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: j['id'], fullName: j['full_name'] ?? '', email: j['email'] ?? '',
    phone: j['phone'], role: j['role'] ?? 'Driver', accountStatus: j['account_status'] ?? 'Active',
  );
}

class Vehicle {
  final int vehicleId;
  final String driverId, label, plateNumber, connectorType;
  final String? make, model, color;
  final int? year;
  final double batteryCapacity;
  final bool isDefault;
  const Vehicle({
    required this.vehicleId,
    required this.driverId,
    this.label = '',
    required this.plateNumber,
    this.make,
    this.model,
    this.year,
    this.color,
    required this.connectorType,
    required this.batteryCapacity,
    required this.isDefault,
  });

  String get displayName => label.trim().isNotEmpty ? label.trim() : plateNumber;

  String? get specsSummary {
    final parts = [
      if (year != null) '$year',
      if ((make ?? '').trim().isNotEmpty) make!.trim(),
      if ((model ?? '').trim().isNotEmpty) model!.trim(),
      if ((color ?? '').trim().isNotEmpty) color!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  factory Vehicle.fromJson(Map<String, dynamic> j) => Vehicle(
    vehicleId: (j['vehicle_id'] as num).toInt(),
    driverId: j['driver_id'],
    label: (j['label'] as String?) ?? '',
    plateNumber: j['plate_number'],
    make: j['make'] as String?,
    model: j['model'] as String?,
    year: (j['year'] as num?)?.toInt(),
    color: j['color'] as String?,
    connectorType: j['connector_type'],
    batteryCapacity: (j['battery_capacity'] as num).toDouble(),
    isDefault: j['is_default'] ?? false,
  );
}

class PaymentMethod {
  final int paymentMethodId;
  final String driverId, paymentToken, label, last4;
  final bool isDefault;
  const PaymentMethod({required this.paymentMethodId, required this.driverId, required this.paymentToken, required this.label, required this.last4, required this.isDefault});

  factory PaymentMethod.fromJson(Map<String, dynamic> j) => PaymentMethod(
    paymentMethodId: (j['payment_method_id'] as num).toInt(), driverId: j['driver_id'],
    paymentToken: j['payment_token'], label: j['label'] ?? 'Card',
    last4: j['last4'] ?? '0000', isDefault: j['is_default'] ?? false,
  );
}

class Charger {
  final int chargerId, stationId;
  final String portId, connectorType, currentType, status;
  final double pricePerKWh;
  final bool isFlagged;
  const Charger({required this.chargerId, required this.stationId, required this.portId, required this.connectorType, required this.currentType, required this.pricePerKWh, required this.status, required this.isFlagged});

  bool get isAvailable => status == 'Available' && !isFlagged;

  factory Charger.fromJson(Map<String, dynamic> j) => Charger(
    chargerId: (j['charger_id'] as num).toInt(), stationId: (j['station_id'] as num).toInt(),
    portId: j['port_id'], connectorType: j['connector_type'], currentType: j['current_type'],
    pricePerKWh: (j['price_per_kwh'] as num).toDouble(), status: j['status'] ?? 'Available',
    isFlagged: j['is_flagged'] ?? false,
  );
}

class Station {
  final int stationId;
  final String name, address, status;
  final double latitude, longitude;
  final List<Charger> chargers;
  final double? distanceKm;
  final bool isFavorite;
  const Station({required this.stationId, required this.name, required this.address, required this.latitude, required this.longitude, required this.status, this.chargers = const [], this.distanceKm, this.isFavorite = false});

  double? get minPrice => chargers.isEmpty ? null : chargers.map((c) => c.pricePerKWh).reduce((a, b) => a < b ? a : b);
  int get availableCount => chargers.where((c) => c.isAvailable).length;

  factory Station.fromJson(Map<String, dynamic> j, {double? distanceKm, bool isFavorite = false}) => Station(
    stationId: (j['station_id'] as num).toInt(), name: j['name'], address: j['address'],
    latitude: (j['latitude'] as num).toDouble(), longitude: (j['longitude'] as num).toDouble(),
    status: j['status'] ?? 'Active', distanceKm: distanceKm, isFavorite: isFavorite,
    chargers: ((j['chargers'] as List?) ?? const []).map((c) => Charger.fromJson(c)).toList(),
  );
}

class Reservation {
  final int reservationId, chargerId;
  final int? vehicleId;
  final String driverId, status, bookingReference;
  final String? stationName, portId, prepaidReference;
  final double? stationLatitude, stationLongitude, targetKWh;
  final DateTime startTime, endTime, checkInDeadline;
  final double quotedPricePerKWh, prepaidAmount;
  final bool isPrepaid;
  const Reservation({
    required this.reservationId,
    required this.driverId,
    required this.chargerId,
    this.vehicleId,
    required this.startTime,
    required this.endTime,
    required this.checkInDeadline,
    required this.status,
    required this.quotedPricePerKWh,
    required this.bookingReference,
    this.stationName,
    this.portId,
    this.stationLatitude,
    this.stationLongitude,
    this.targetKWh,
    this.isPrepaid = false,
    this.prepaidAmount = 0,
    this.prepaidReference,
  });

  factory Reservation.fromJson(Map<String, dynamic> j) => Reservation(
    reservationId: (j['reservation_id'] as num).toInt(),
    driverId: j['driver_id'] ?? '',
    chargerId: (j['charger_id'] as num).toInt(),
    vehicleId: (j['vehicle_id'] as num?)?.toInt(),
    startTime: DateTime.parse(j['start_time']),
    endTime: DateTime.parse(j['end_time']),
    checkInDeadline: DateTime.parse(j['check_in_deadline']),
    status: j['status'] ?? 'Confirmed',
    quotedPricePerKWh: (j['quoted_price_per_kwh'] as num).toDouble(),
    bookingReference: j['booking_reference'],
    stationName: j['station_name'] ?? j['chargers']?['stations']?['name'],
    portId: j['port_id'] ?? j['chargers']?['port_id'],
    stationLatitude: ((j['station_latitude'] ?? j['chargers']?['stations']?['latitude']) as num?)?.toDouble(),
    stationLongitude: ((j['station_longitude'] ?? j['chargers']?['stations']?['longitude']) as num?)?.toDouble(),
    targetKWh: (j['target_kwh'] as num?)?.toDouble(),
    isPrepaid: (j['is_prepaid'] as bool?) ?? false,
    prepaidAmount: (j['prepaid_amount'] as num?)?.toDouble() ?? 0,
    prepaidReference: j['prepaid_reference'] as String?,
  );
}

class ChargingSession {
  final int sessionId, chargerId;
  final int? reservationId;
  final String driverId;
  final String? stationName, portId, paymentStatus;
  final DateTime startedAt;
  final DateTime? endedAt;
  final double energyKWh, rateApplied, totalCost, prepaidAmount;
  final double? targetKWh;
  final bool isPrepaid;
  const ChargingSession({
    required this.sessionId,
    this.reservationId,
    required this.driverId,
    required this.chargerId,
    required this.startedAt,
    this.endedAt,
    required this.energyKWh,
    required this.rateApplied,
    required this.totalCost,
    this.targetKWh,
    this.isPrepaid = false,
    this.prepaidAmount = 0,
    this.stationName,
    this.portId,
    this.paymentStatus,
  });

  bool get isActive => endedAt == null;

  static String? _parsePaymentStatus(dynamic raw) {
    if (raw is Map<String, dynamic>) return raw['status'] as String?;
    if (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>) {
      return (raw.first as Map<String, dynamic>)['status'] as String?;
    }
    return null;
  }

  factory ChargingSession.fromJson(Map<String, dynamic> j) => ChargingSession(
    sessionId: (j['session_id'] as num).toInt(),
    reservationId: (j['reservation_id'] as num?)?.toInt(),
    driverId: j['driver_id'] ?? '',
    chargerId: (j['charger_id'] as num).toInt(),
    startedAt: DateTime.parse(j['started_at']),
    endedAt: j['ended_at'] != null ? DateTime.parse(j['ended_at']) : null,
    energyKWh: (j['energy_delivered_kwh'] as num?)?.toDouble() ?? 0,
    rateApplied: (j['price_per_kwh_applied'] as num).toDouble(),
    totalCost: (j['total_cost'] as num?)?.toDouble() ?? 0,
    targetKWh: (j['target_kwh'] as num?)?.toDouble(),
    isPrepaid: (j['is_prepaid'] as bool?) ?? false,
    prepaidAmount: (j['prepaid_amount'] as num?)?.toDouble() ?? 0,
    stationName: j['chargers']?['stations']?['name'],
    portId: j['chargers']?['port_id'],
    paymentStatus: _parsePaymentStatus(j['payments']),
  );
}

class PaymentReceipt {
  final int? receiptId, sessionId;
  final String paymentReference, status;
  final double totalCost, energyKWh, rateApplied;
  final String? stationName, portId, failureReason;
  final DateTime? issuedAt, startedAt, endedAt;
  const PaymentReceipt({
    this.receiptId,
    this.sessionId,
    required this.paymentReference,
    required this.status,
    required this.totalCost,
    required this.energyKWh,
    required this.rateApplied,
    this.stationName,
    this.portId,
    this.issuedAt,
    this.startedAt,
    this.endedAt,
    this.failureReason,
  });

  Duration? get duration =>
      (startedAt != null && endedAt != null) ? endedAt!.difference(startedAt!) : null;

  factory PaymentReceipt.fromJson(Map<String, dynamic> j) => PaymentReceipt(
    receiptId: (j['receipt_id'] as num?)?.toInt(),
    sessionId: (j['session_id'] as num?)?.toInt(),
    paymentReference: j['payment_reference'],
    status: j['status'] ?? 'Pending',
    totalCost: ((j['total_cost'] ?? j['amount']) as num?)?.toDouble() ?? 0,
    energyKWh: (j['energy_kwh'] as num?)?.toDouble() ?? 0,
    rateApplied: (j['rate_applied'] as num?)?.toDouble() ?? 0,
    stationName: j['station_name'],
    portId: j['port_id'],
    failureReason: j['reason'],
    issuedAt: j['issued_at'] != null ? DateTime.parse(j['issued_at']) : null,
    startedAt: j['started_at'] != null ? DateTime.parse(j['started_at']) : null,
    endedAt: j['ended_at'] != null ? DateTime.parse(j['ended_at']) : null,
  );
}
