// =============================================================================
// FILE: phone_app/lib/services/reservation_service.dart (Simplified)
// LAYER: Business Logic (RSV-1, RSV-4, RSV-5)
// =============================================================================

import '../data/models.dart';
import '../data/supabase_client.dart';

class ReservationService {
  Future<Reservation> reserveSlot({
    required int chargerId,
    required int vehicleId,
    required DateTime start,
    required DateTime end,
  }) async {
    final data = await supabase.rpc(
      'rpc_reserve_slot',
      params: {
        'p_charger_id': chargerId,
        'p_vehicle_id': vehicleId,
        'p_start_time': start.toUtc().toIso8601String(),
        'p_end_time': end.toUtc().toIso8601String(),
      },
    );
    return Reservation.fromJson(Map<String, dynamic>.from(data));
  }

  Future<Reservation> modifyReservation({
    required int reservationId,
    required int newChargerId,
    required DateTime newStart,
    required DateTime newEnd,
  }) async {
    final data = await supabase.rpc(
      'rpc_modify_reservation',
      params: {
        'p_reservation_id': reservationId,
        'p_new_charger_id': newChargerId,
        'p_new_start_time': newStart.toUtc().toIso8601String(),
        'p_new_end_time': newEnd.toUtc().toIso8601String(),
      },
    );
    return Reservation.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> cancelReservation(int reservationId) async {
    final row = await supabase
        .from('reservations')
        .update({'status': 'Cancelled'})
        .eq('reservation_id', reservationId)
        .eq('status', 'Confirmed')
        .gt('start_time', DateTime.now().toUtc().toIso8601String())
        .select('reservation_id')
        .maybeSingle();
    if (row == null) {
      throw StateError('This reservation can no longer be cancelled.');
    }
  }

  Future<void> expireNoShows() async {
    try {
      await supabase.rpc('rpc_expire_no_shows');
    } catch (_) {
      // Best-effort sweep; pg_cron also runs periodically on the backend.
    }
  }

  Future<List<Reservation>> getUpcomingReservations() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return const [];
    await expireNoShows();
    final rows = await supabase
        .from('reservations')
        .select('*, chargers(port_id, stations(name))')
        .eq('driver_id', uid)
        .inFilter('status', ['Confirmed', 'CheckedIn'])
        .order('start_time', ascending: true);
    return rows.map(Reservation.fromJson).toList();
  }
}
