import '../data/models.dart';
import '../data/supabase_client.dart';

class StationService {
  Future<List<Station>> getStations() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await supabase
        .from('stations')
        .select('*, chargers(*)')
        .eq('status', 'Active');
    final favorites = await supabase
        .from('favorite_stations')
        .select('station_id')
        .eq('driver_id', uid);
    final favoriteIds = favorites.map((row) => row['station_id']).toSet();
    return rows
        .map(
          (row) => Station.fromJson(
            row,
            isFavorite: favoriteIds.contains(row['station_id']),
          ),
        )
        .toList();
  }

  Future<void> setFavorite(int stationId, bool favorite) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) throw StateError('Please sign in.');
    final table = supabase.from('favorite_stations');
    if (favorite) {
      await table.upsert({'driver_id': uid, 'station_id': stationId});
    } else {
      await table.delete().eq('driver_id', uid).eq('station_id', stationId);
    }
  }
}
