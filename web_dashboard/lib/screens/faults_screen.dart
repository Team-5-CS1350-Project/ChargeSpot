import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../data/supabase_client.dart';
import '../services/station_fault_service.dart';
import 'ui_helpers.dart';

class FaultsScreen extends StatefulWidget {
  const FaultsScreen({super.key});

  @override
  State<FaultsScreen> createState() => _FaultsScreenState();
}

class _FaultsScreenState extends State<FaultsScreen> {
  final _service = StationFaultService();
  int? _stationId;
  late Future<List<Station>> _stations = _service.getStations();
  late Stream<List<Charger>> _stream = _service.watchFlaggedChargers();

  void _reload() => setState(() {
    _stations = _service.getStations();
    _stream = _service.watchFlaggedChargers();
  });

  Future<void> _editFault(Charger c) async {
    final notes = TextEditingController(text: c.flagNotes);
    var status = c.status, flagged = c.isFlagged;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Manage Charger ${c.portId}'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              stringDropdown('Status', status, kChargerStatuses, (v) => setS(() => status = v)),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Flagged for maintenance'), value: flagged, onChanged: (v) => setS(() => flagged = v)),
              TextField(controller: notes, maxLines: 3, decoration: const InputDecoration(labelText: 'Maintenance Notes')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await runAction(context, () => _service.updateFaultStatus(c.chargerId, status: status, isFlagged: flagged, notes: notes.text), ok: 'Charger ${c.portId} updated.');
    }
    notes.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      pageHeader(context, 'Fault Alerts & Flagged Chargers', onRefresh: _reload),
      const SizedBox(height: 12),
      Expanded(
        child: FutureBuilder<List<Station>>(
          future: _stations,
          builder: (context, snap) {
            final stations = snap.data ?? const [];
            final names = {for (final s in stations) s.stationId: s.name};
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 300,
                  child: DropdownButtonFormField<int?>(
                    initialValue: _stationId,
                    decoration: const InputDecoration(labelText: 'Filter by Station'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('All Stations')),
                      for (final s in stations) DropdownMenuItem<int?>(value: s.stationId, child: Text(s.name)),
                    ],
                    onChanged: (v) => setState(() => _stationId = v),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: StreamBuilder<List<Charger>>(
                  stream: _stream,
                  builder: (context, faultSnap) {
                    if (faultSnap.hasError) return Text(faultSnap.error.toString());
                    if (!faultSnap.hasData) return const Center(child: CircularProgressIndicator());
                    final list = faultSnap.data!.where((c) => _stationId == null || c.stationId == _stationId).toList();
                    if (list.isEmpty) return const Center(child: Text('No flagged or out-of-service chargers.'));
                    return ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final c = list[i];
                        final stale = c.isStale(AppConfig.staleHeartbeatThreshold);
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: Icon(
                              stale ? Icons.signal_wifi_off : Icons.warning_amber_rounded,
                              color: Colors.red,
                            ),
                            title: Text('${names[c.stationId] ?? 'Station #${c.stationId}'} · Port ${c.portId}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              'Notes: ${c.flagNotes ?? (stale ? 'No heartbeat signal for >${AppConfig.staleHeartbeatThreshold.inMinutes} min' : 'None')}\n'
                              'Last Heartbeat: ${c.lastHeartbeatAt != null ? formatDateTime(c.lastHeartbeatAt!) : 'Unknown'}',
                            ),
                            trailing: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                              if (stale) const StatusBadge('Stale Signal'),
                              StatusBadge(c.status),
                              OutlinedButton(onPressed: () => _editFault(c), child: const Text('Notes / Status')),
                              if (stale && !c.isFlagged)
                                FilledButton.tonal(
                                  onPressed: () => runAction(
                                    context,
                                    () => _service.updateFaultStatus(
                                      c.chargerId,
                                      status: 'OutOfService',
                                      isFlagged: true,
                                      notes: 'Flagged: charger stopped sending heartbeat signals.',
                                    ),
                                    ok: 'Charger ${c.portId} flagged Out of Service.',
                                  ),
                                  child: const Text('Flag Out of Service'),
                                ),
                              FilledButton(
                                onPressed: () => runAction(context, () => _service.returnToService(c.chargerId), ok: 'Charger ${c.portId} returned to service.'),
                                child: const Text('Return to Service'),
                              ),
                            ]),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    ]),
  );
}
