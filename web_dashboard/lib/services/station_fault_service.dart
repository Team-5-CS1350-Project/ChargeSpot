import 'dart:async';

import '../data/models.dart';
import '../data/supabase_client.dart';

class StationFaultService {
  Future<List<Station>> getStations() async => (await supabase
          .from('stations')
          .select('*, chargers(*)')
          .order('station_id'))
      .map(Station.fromJson)
      .toList();

  Future<void> saveStation({
    int? stationId,
    required String name,
    required String address,
    required double lat,
    required double lng,
    required String status,
  }) async {
    final data = {
      'name': name.trim(),
      'address': address.trim(),
      'latitude': lat,
      'longitude': lng,
      'status': status,
    };
    if (stationId == null) {
      await supabase.from('stations').insert(data);
    } else {
      await supabase.from('stations').update(data).eq('station_id', stationId);
    }
  }

  Future<void> deleteStation(int id) =>
      supabase.from('stations').delete().eq('station_id', id);

  Future<void> saveCharger({
    int? chargerId,
    required int stationId,
    required String portId,
    required String connector,
    required String currentType,
    required double price,
    required String status,
  }) async {
    final data = {
      'station_id': stationId,
      'port_id': portId.trim(),
      'connector_type': connector,
      'current_type': currentType,
      'price_per_kwh': price,
      'status': status,
      'is_flagged': status == 'OutOfService',
    };
    if (chargerId == null) {
      await supabase.from('chargers').insert(data);
    } else {
      await supabase.from('chargers').update(data).eq('charger_id', chargerId);
    }
  }

  Future<void> deleteCharger(int id) =>
      supabase.from('chargers').delete().eq('charger_id', id);

  Stream<List<Charger>> watchFlaggedChargers() {
    late final StreamController<List<Charger>> controller;
    StreamSubscription<List<Map<String, dynamic>>>? sub;
    Timer? ticker;
    List<Charger>? latest;

    void emitFiltered() {
      if (latest == null || controller.isClosed) return;
      controller.add(latest!
          .where((c) =>
              c.isFlagged ||
              c.status == 'OutOfService' ||
              c.isStale(AppConfig.staleHeartbeatThreshold))
          .toList());
    }

    controller = StreamController<List<Charger>>(
      onListen: () {
        sub = supabase
            .from('chargers')
            .stream(primaryKey: ['charger_id'])
            .listen(
              (rows) {
                latest = rows.map(Charger.fromJson).toList();
                emitFiltered();
              },
              onError: controller.addError,
            );
        ticker = Timer.periodic(
          AppConfig.faultAlertRefreshInterval,
          (_) => emitFiltered(),
        );
      },
      onCancel: () async {
        ticker?.cancel();
        await sub?.cancel();
      },
    );
    return controller.stream;
  }

  Future<void> updateFaultStatus(
    int chargerId, {
    required String status,
    required bool isFlagged,
    String? notes,
  }) => supabase
      .from('chargers')
      .update({
        'status': status,
        'is_flagged': isFlagged,
        'flag_notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      })
      .eq('charger_id', chargerId);

  Future<void> returnToService(int chargerId) =>
      updateFaultStatus(chargerId, status: 'Available', isFlagged: false);

  Future<List<AuditLogEntry>> getAuditHistory() async {
    final (sLogs, cLogs, users) = await (
      supabase.from('station_change_logs').select().order('changed_at', ascending: false).limit(100),
      supabase.from('charger_change_logs').select().order('changed_at', ascending: false).limit(100),
      supabase.from('users').select('id, full_name, email'),
    ).wait;
    final names = {
      for (final u in users) u['id'] as String: '${u['full_name']} (${u['email']})',
    };
    return [
      ...sLogs.map((r) => AuditLogEntry.fromJson(r, 'Station', names: names)),
      ...cLogs.map((r) => AuditLogEntry.fromJson(r, 'Charger', names: names)),
    ]..sort((a, b) => b.changedAt.compareTo(a.changedAt));
  }
}
