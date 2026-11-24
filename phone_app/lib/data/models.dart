// =============================================================================
// FILE: phone_app/lib/data/models.dart
// LAYER: Infrastructure / Domain Models (Phase 2 Section 8.4 Class Diagram)
// =============================================================================
// ENUMS (match backend/schema.sql exact values):
//   AccountStatus, UserRole, ConnectorType, CurrentType, StationStatus,
//   ChargerStatus, ReservationStatus, PaymentStatus
//
// MODEL CLASSES TO DEFINE (with fromJson / toJson):
//   1. UserProfile (User/Driver: userId, fullName, email, phone, role, accountStatus)
//   2. Vehicle (vehicleId, driverId, plateNumber, connectorType, batteryCapacity, isDefault)
//   3. PaymentMethod (paymentMethodId, driverId, paymentToken, label, last4, isDefault)
//   4. Station (stationId, name, address, latitude, longitude, status, chargers, distanceKm, isFavorite)
//   5. Charger (chargerId, stationId, portId, connectorType, currentType, pricePerKWh, status)
//   6. Reservation (reservationId, driverId, chargerId, vehicleId, startTime, endTime,
//                   checkInDeadline, status, quotedPricePerKWh, bookingReference)
//   7. ChargingSession (sessionId, reservationId?, driverId, chargerId, startedAt, endedAt?,
//                       energyDeliveredKWh, pricePerKWhApplied, totalCost)
//   8. Payment & Receipt (paymentId, sessionId, amount, status, paidAt?, paymentReference,
//                         receiptId, issuedAt, stationName, duration)
// =============================================================================
