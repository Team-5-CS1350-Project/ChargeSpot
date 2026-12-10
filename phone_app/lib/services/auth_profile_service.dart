// =============================================================================
// FILE: phone_app/lib/services/auth_profile_service.dart (Simplified)
// LAYER: Business Logic (AUTH-1, AUTH-3, DRV-1, DRV-3, DRV-4)
// =============================================================================

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/supabase_client.dart';

class AuthProfileService {
  static String get _redirectUrl => kIsWeb
      ? Uri.base.replace(query: '', fragment: '').toString()
      : 'sa.chargespot.driver://auth/';

  String get _uid =>
      supabase.auth.currentUser?.id ??
      (throw Exception('Please sign in first.'));

  // --- AUTH [AUTH-1, AUTH-3, DRV-4] ---

  Future<UserProfile?> registerDriver({
    required String fullName,
    required String email,
    required String password,
    String? phone,
  }) async {
    final res = await supabase.auth.signUp(
      email: email.trim(),
      password: password,
      emailRedirectTo: _redirectUrl,
      data: {'full_name': fullName.trim(), 'phone': phone?.trim()},
    );
    if (res.user == null) throw Exception('Registration failed.');
    return res.session == null ? null : getCurrentProfile();
  }

  Future<UserProfile> signIn(String email, String password) async {
    await supabase.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    final profile = await getCurrentProfile();
    if (profile.accountStatus != 'Active' || profile.role != 'Driver') {
      await supabase.auth.signOut();
      throw Exception('An active driver account is required.');
    }
    return profile;
  }

  Future<void> sendPasswordReset(String email) => supabase.auth
      .resetPasswordForEmail(email.trim(), redirectTo: _redirectUrl);

  Future<void> updatePassword(String password) async {
    await supabase.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() => supabase.auth.signOut();

  Future<UserProfile> getCurrentProfile() async => UserProfile.fromJson(
    await supabase.from('users').select().eq('id', _uid).single(),
  );

  Future<void> deactivateAccount() async {
    final (activeRes, activeSessions) = await (
      supabase
          .from('reservations')
          .select('reservation_id')
          .eq('driver_id', _uid)
          .inFilter('status', ['Confirmed', 'CheckedIn']),
      supabase
          .from('charging_sessions')
          .select('session_id')
          .eq('driver_id', _uid)
          .isFilter('ended_at', null),
    ).wait;
    if (activeRes.isNotEmpty) {
      throw Exception('Cancel active reservations before deactivating.');
    }
    if (activeSessions.isNotEmpty) {
      throw Exception('End your active charging session before deactivating.');
    }
    await supabase
        .from('users')
        .update({'account_status': 'Deactivated'})
        .eq('id', _uid);
    await supabase.auth.signOut();
  }

  // --- VEHICLES [DRV-1] ---

  Future<List<Vehicle>> getVehicles() async {
    final rows = await supabase
        .from('vehicles')
        .select()
        .eq('driver_id', _uid)
        .order('is_default', ascending: false);
    return rows.map(Vehicle.fromJson).toList();
  }

  Future<Vehicle> addVehicle({
    required String label,
    required String plate,
    String? make,
    String? model,
    int? year,
    String? color,
    required String connector,
    required double batteryKWh,
    bool isDefault = false,
  }) async {
    if (isDefault) {
      await supabase
          .from('vehicles')
          .update({'is_default': false})
          .eq('driver_id', _uid);
    }
    final cleanMake = make?.trim();
    final cleanModel = model?.trim();
    final cleanColor = color?.trim();
    final row = await supabase
        .from('vehicles')
        .insert({
          'driver_id': _uid,
          'label': label.trim(),
          'plate_number': plate.trim().toUpperCase(),
          'make': cleanMake == null || cleanMake.isEmpty ? null : cleanMake,
          'model': cleanModel == null || cleanModel.isEmpty ? null : cleanModel,
          'year': year,
          'color': cleanColor == null || cleanColor.isEmpty ? null : cleanColor,
          'connector_type': connector,
          'battery_capacity': batteryKWh,
          'is_default': isDefault,
        })
        .select()
        .single();
    return Vehicle.fromJson(row);
  }

  Future<void> setDefaultVehicle(int id) async {
    await supabase
        .from('vehicles')
        .update({'is_default': false})
        .eq('driver_id', _uid);
    await supabase
        .from('vehicles')
        .update({'is_default': true})
        .eq('vehicle_id', id)
        .eq('driver_id', _uid);
  }

  Future<void> deleteVehicle(int id) => supabase
      .from('vehicles')
      .delete()
      .eq('vehicle_id', id)
      .eq('driver_id', _uid);

  // --- SIMULATED PAYMENT METHODS [DRV-1] ---

  Future<List<PaymentMethod>> getPaymentMethods() async {
    final rows = await supabase
        .from('payment_methods')
        .select()
        .eq('driver_id', _uid)
        .order('is_default', ascending: false);
    return rows.map(PaymentMethod.fromJson).toList();
  }

  Future<PaymentMethod> addPaymentMethod({
    required String label,
    required String last4,
    bool simulateFailFirst = false,
    bool isDefault = false,
  }) async {
    if (isDefault) {
      await supabase
          .from('payment_methods')
          .update({'is_default': false})
          .eq('driver_id', _uid);
    }
    final token =
        '${simulateFailFirst ? 'tok_fail_' : 'tok_ok_'}${DateTime.now().millisecondsSinceEpoch}_$last4';
    final row = await supabase
        .from('payment_methods')
        .insert({
          'driver_id': _uid,
          'payment_token': token,
          'label': label.trim(),
          'last4': last4.trim(),
          'is_default': isDefault,
        })
        .select()
        .single();
    return PaymentMethod.fromJson(row);
  }

  Future<void> deletePaymentMethod(int id) => supabase
      .from('payment_methods')
      .delete()
      .eq('payment_method_id', id)
      .eq('driver_id', _uid);

  Future<void> updateVehicle(
    int id, {
    required String label,
    required String plate,
    String? make,
    String? model,
    int? year,
    String? color,
    required String connector,
    required double batteryKWh,
  }) async {
    final cleanMake = make?.trim();
    final cleanModel = model?.trim();
    final cleanColor = color?.trim();
    await supabase
        .from('vehicles')
        .update({
          'label': label.trim(),
          'plate_number': plate.trim().toUpperCase(),
          'make': cleanMake == null || cleanMake.isEmpty ? null : cleanMake,
          'model': cleanModel == null || cleanModel.isEmpty ? null : cleanModel,
          'year': year,
          'color': cleanColor == null || cleanColor.isEmpty ? null : cleanColor,
          'connector_type': connector,
          'battery_capacity': batteryKWh,
        })
        .eq('vehicle_id', id)
        .eq('driver_id', _uid);
  }

  Future<void> setDefaultPaymentMethod(int id) async {
    final uid = _uid;
    await supabase
        .from('payment_methods')
        .update({'is_default': false})
        .eq('driver_id', uid)
        .eq('is_default', true);
    await supabase
        .from('payment_methods')
        .update({'is_default': true})
        .eq('payment_method_id', id)
        .eq('driver_id', uid);
  }

  // --- HISTORY (NEWEST FIRST) [DRV-3] ---

  Future<List<Reservation>> getReservationHistory() async {
    final rows = await supabase
        .from('reservations')
        .select('*, chargers(port_id, stations(name, latitude, longitude))')
        .eq('driver_id', _uid)
        .order('start_time', ascending: false);
    return rows.map(Reservation.fromJson).toList();
  }

  Future<List<ChargingSession>> getChargingHistory() async {
    final rows = await supabase
        .from('charging_sessions')
        .select('*, chargers(port_id, stations(name)), payments(status)')
        .eq('driver_id', _uid)
        .order('started_at', ascending: false);
    return rows.map(ChargingSession.fromJson).toList();
  }
}
