import '../data/models.dart';
import '../data/supabase_client.dart';

class UserAdminService {
  Future<List<UserRecord>> searchDrivers({
    String query = '',
    String? status,
  }) async {
    var req = supabase.from('users').select().eq('role', 'Driver');
    if (status != null && status.isNotEmpty) {
      req = req.eq('account_status', status);
    }
    final rows = await req.order('created_at', ascending: false);
    final q = query.trim().toLowerCase();
    return rows.map((r) => UserRecord.fromJson(r)).where((u) {
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          (u.phone?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  Future<void> suspendDriver(String userId) => supabase
      .from('users')
      .update({'account_status': 'Suspended'})
      .eq('id', userId);

  Future<void> reactivateDriver(String userId) => supabase
      .from('users')
      .update({'account_status': 'Active'})
      .eq('id', userId);
}
