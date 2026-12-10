// =============================================================================
// FILE: web_dashboard/lib/services/admin_auth_service.dart (Simplified)
// LAYER: Business Logic (AUTH-1 SystemAdmin Guard, AUTH-3)
// =============================================================================

import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/models.dart';
import '../data/supabase_client.dart';

class AdminAuthService {
  static String get _redirectUrl =>
      Uri.base.replace(query: '', fragment: '').toString();

  Future<UserRecord> signIn(String email, String password) async {
    await supabase.auth.signInWithPassword(email: email.trim(), password: password);
    final admin = await getCurrentAdmin();
    if (admin == null) {
      await supabase.auth.signOut();
      throw Exception('Access denied. Active SystemAdmin account required.');
    }
    return admin;
  }

  Future<UserRecord?> getCurrentAdmin() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    final row = await supabase.from('users').select().eq('id', uid).maybeSingle();
    if (row == null) return null;
    final user = UserRecord.fromJson(row);
    return (user.role == 'SystemAdmin' && user.accountStatus == 'Active') ? user : null;
  }

  Future<void> sendPasswordReset(String email) =>
      supabase.auth.resetPasswordForEmail(email.trim(), redirectTo: _redirectUrl);

  Future<void> updatePassword(String password) async {
    await supabase.auth.updateUser(UserAttributes(password: password));
  }

  Future<void> signOut() => supabase.auth.signOut();
}
