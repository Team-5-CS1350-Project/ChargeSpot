// =============================================================================
// FILE: phone_app/lib/services/charging_billing_service.dart (Simplified)
// LAYER: Business Logic (CHG-1, CHG-3..7)
// =============================================================================

import '../data/models.dart';
import '../data/supabase_client.dart';

class ChargingBillingService {
  Future<ChargingSession> checkIn(String bookingReference) async {
    final data = await supabase.rpc(
      'rpc_check_in_reservation',
      params: {'p_booking_reference': bookingReference.trim()},
    );
    return ChargingSession.fromJson(Map<String, dynamic>.from(data));
  }

  Future<ChargingSession?> getActiveSession() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await supabase
        .from('charging_sessions')
        .select('*, chargers(port_id, stations(name))')
        .eq('driver_id', uid)
        .isFilter('ended_at', null)
        .order('started_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : ChargingSession.fromJson(row);
  }

  Future<ChargingSession> getSession(int sessionId) async {
    final row = await supabase
        .from('charging_sessions')
        .select('*, chargers(port_id, stations(name))')
        .eq('session_id', sessionId)
        .single();
    return ChargingSession.fromJson(row);
  }

  /// Realtime live session updates (kWh, running cost & auto-end) [CHG-7].
  Stream<ChargingSession?> watchSession(int sessionId) => supabase
      .from('charging_sessions')
      .stream(primaryKey: ['session_id'])
      .eq('session_id', sessionId)
      .map(
        (rows) => rows.isEmpty ? null : ChargingSession.fromJson(rows.first),
      );

  /// Ends session, computes cost, runs idempotent payment & issues receipt [CHG-3..6].
  Future<PaymentReceipt> endAndPaySession(
    int sessionId, {
    int? paymentMethodId,
    bool simulateFail = false,
  }) async {
    final data = await supabase.rpc(
      'rpc_end_and_pay_session',
      params: {
        'p_session_id': sessionId,
        'p_payment_method_id': paymentMethodId,
        'p_simulate_fail': simulateFail,
      },
    );
    return PaymentReceipt.fromJson(Map<String, dynamic>.from(data));
  }

  Future<PaymentReceipt?> getReceiptForSession(int sessionId) async {
    final row = await supabase
        .from('payments')
        .select(
          '*, receipts(*), charging_sessions(energy_delivered_kwh, price_per_kwh_applied, chargers(port_id, stations(name)))',
        )
        .eq('session_id', sessionId)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    final s = row['charging_sessions'];
    return PaymentReceipt(
      receiptId: (row['receipts']?['receipt_id'] as num?)?.toInt(),
      paymentReference: row['payment_reference'],
      status: row['status'] ?? 'Pending',
      totalCost: (row['amount'] as num).toDouble(),
      energyKWh: (s?['energy_delivered_kwh'] as num?)?.toDouble() ?? 0,
      rateApplied: (s?['price_per_kwh_applied'] as num?)?.toDouble() ?? 0,
      stationName: s?['chargers']?['stations']?['name'],
      portId: s?['chargers']?['port_id'],
      issuedAt: row['receipts']?['issued_at'] != null
          ? DateTime.parse(row['receipts']['issued_at'])
          : null,
      failureReason: row['failure_reason'],
    );
  }
}
