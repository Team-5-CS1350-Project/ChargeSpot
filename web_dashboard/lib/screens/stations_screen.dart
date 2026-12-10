import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../data/supabase_client.dart';
import '../services/station_fault_service.dart';
import 'ui_helpers.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});

  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final _service = StationFaultService();
  final _search = TextEditingController(), _auditFilter = TextEditingController();
  late Future<List<Station>> _stations = _service.getStations();
  late Future<List<AuditLogEntry>> _audits = _service.getAuditHistory();
  StreamSubscription<List<Map<String, dynamic>>>? _chargersSub;
  bool _initialRealtimeReceived = false;

  @override
  void initState() {
    super.initState();
    _chargersSub = supabase
        .from('chargers')
        .stream(primaryKey: ['charger_id'])
        .listen(
          (_) {
            if (!_initialRealtimeReceived) {
              _initialRealtimeReceived = true;
              return;
            }
            if (mounted) {
              setState(() {
                _stations = _service.getStations();
              });
            }
          },
          onError: (_) {},
        );
  }

  @override
  void dispose() {
    _chargersSub?.cancel();
    _search.dispose();
    _auditFilter.dispose();
    super.dispose();
  }

  void _reload() => setState(() {
    _stations = _service.getStations();
    _audits = _service.getAuditHistory();
  });

  Future<bool> _formDialog(String title, GlobalKey<FormState> form, List<Widget> Function(StateSetter) fields) async =>
      (await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 400,
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final w in fields(setS)) Padding(padding: const EdgeInsets.only(bottom: 10), child: w)],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('Save')),
            ],
          ),
        ),
      )) == true;

  Future<void> _stationDialog([Station? s]) async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: s?.name), addr = TextEditingController(text: s?.address);
    final lat = TextEditingController(text: s?.latitude.toString() ?? '24.7136');
    final lng = TextEditingController(text: s?.longitude.toString() ?? '46.6753');
    var status = s?.status ?? 'Active';

    final ok = await _formDialog(s == null ? 'Add Station' : 'Edit Station', form, (setS) => [
      TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Station Name'), validator: validateRequired),
      TextFormField(controller: addr, decoration: const InputDecoration(labelText: 'Address'), validator: validateRequired),
      Row(children: [
        Expanded(child: TextFormField(controller: lat, decoration: const InputDecoration(labelText: 'Latitude'), validator: validateLat)),
        const SizedBox(width: 8),
        Expanded(child: TextFormField(controller: lng, decoration: const InputDecoration(labelText: 'Longitude'), validator: validateLng)),
      ]),
      stringDropdown('Status', status, kStationStatuses, (v) => setS(() => status = v)),
    ]);
    if (ok && mounted) {
      if (await runAction(context, () => _service.saveStation(stationId: s?.stationId, name: name.text, address: addr.text, lat: double.parse(lat.text.trim()), lng: double.parse(lng.text.trim()), status: status), ok: 'Station saved.')) _reload();
    }
    for (final c in [name, addr, lat, lng]) { c.dispose(); }
  }

  Future<void> _chargerDialog(Station st, [Charger? ch]) async {
    final form = GlobalKey<FormState>();
    final port = TextEditingController(text: ch?.portId), price = TextEditingController(text: ch?.pricePerKWh.toString() ?? '1.50');
    var connector = ch?.connectorType ?? kConnectors.first, current = ch?.currentType ?? kCurrentTypes.first, status = ch?.status ?? 'Available';

    final ok = await _formDialog(ch == null ? 'Add Charger' : 'Edit Charger', form, (setS) => [
      TextFormField(
        controller: port,
        decoration: const InputDecoration(labelText: 'Port ID (e.g. A1)'),
        validator: (v) {
          final req = validateRequired(v);
          if (req != null) return req;
          final dup = st.chargers.any((x) => x.portId.toLowerCase() == v!.trim().toLowerCase() && x.chargerId != ch?.chargerId);
          return dup ? 'Port ID already exists in this station' : null;
        },
      ),
      stringDropdown('Connector', connector, kConnectors, (v) => setS(() => connector = v)),
      stringDropdown('Current Type', current, kCurrentTypes, (v) => setS(() => current = v)),
      TextFormField(controller: price, decoration: const InputDecoration(labelText: 'Price per kWh (SAR)'), validator: validatePositivePrice),
      stringDropdown('Status', status, kChargerStatuses, (v) => setS(() => status = v)),
    ]);
    if (ok && mounted) {
      if (await runAction(context, () => _service.saveCharger(chargerId: ch?.chargerId, stationId: st.stationId, portId: port.text, connector: connector, currentType: current, price: double.parse(price.text.trim()), status: status), ok: 'Charger saved.')) _reload();
    }
    port.dispose();
    price.dispose();
  }

  Future<void> _delete(String label, Future<void> Function() fn) async {
    if (!await confirmDialog(
          context,
          'Delete $label?',
          body: 'This permanently deletes $label and any linked chargers, reservations, charging sessions, and receipts.\n\nTo preserve financial history, edit the status to Inactive or OutOfService instead.',
          action: 'Delete Permanently',
        ) ||
        !mounted) {
      return;
    }
    if (await runAction(context, fn, ok: '$label deleted.')) _reload();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: pageHeader(context, 'Stations & Audit Logs', onRefresh: _reload, actions: [
          FilledButton.icon(onPressed: () => _stationDialog(), icon: const Icon(Icons.add), label: const Text('Add Station')),
          const SizedBox(width: 8),
        ]),
      ),
      const TabBar(tabs: [Tab(text: 'Stations & Chargers'), Tab(text: 'Audit History (Read-Only)')]),
      Expanded(child: TabBarView(children: [_stationsTab(), _auditTab()])),
    ]),
  );

  Widget _stationsTab() => Column(children: [
    Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Search stations by name or address...', prefixIcon: Icon(Icons.search))),
    ),
    Expanded(
      child: LoadView(
        future: _stations,
        onRetry: _reload,
        builder: (list) {
          final q = _search.text.trim().toLowerCase();
          final items = list.where((s) => '${s.name} ${s.address}'.toLowerCase().contains(q)).toList();
          if (items.isEmpty) return const Center(child: Text('No stations found.'));
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final s = items[i];
              return Card(
                child: ExpansionTile(
                  title: Row(children: [Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700))), StatusBadge(s.status)]),
                  subtitle: Text('${s.address} · ${s.chargers.length} charger(s)'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(tooltip: 'Add Charger', onPressed: () => _chargerDialog(s), icon: const Icon(Icons.add_circle_outline)),
                    IconButton(tooltip: 'Edit Station', onPressed: () => _stationDialog(s), icon: const Icon(Icons.edit_outlined)),
                    IconButton(tooltip: 'Delete Station', onPressed: () => _delete(s.name, () => _service.deleteStation(s.stationId)), icon: const Icon(Icons.delete_outline)),
                  ]),
                  children: [
                    if (s.chargers.isEmpty)
                      const Padding(padding: EdgeInsets.all(16), child: Text('No chargers yet.'))
                    else
                      simpleTable(
                        const ['Port', 'Connector', 'Current', 'Rate', 'Status', 'Actions'],
                        [
                          for (final c in s.chargers) [
                            Text(c.portId),
                            Text(c.connectorType),
                            Text(c.currentType),
                            Text('${formatMoney(c.pricePerKWh)}/kWh'),
                            StatusBadge(c.status),
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(tooltip: 'Edit', onPressed: () => _chargerDialog(s, c), icon: const Icon(Icons.edit_outlined, size: 18)),
                              IconButton(
                                tooltip: c.status == 'OutOfService' ? 'Set Available' : 'Set Out of Service',
                                onPressed: () async {
                                  final next = c.status == 'OutOfService' ? 'Available' : 'OutOfService';
                                  if (await runAction(context, () => _service.updateFaultStatus(c.chargerId, status: next, isFlagged: next == 'OutOfService'))) _reload();
                                },
                                icon: const Icon(Icons.power_settings_new, size: 18),
                              ),
                              IconButton(tooltip: 'Delete', onPressed: () => _delete('Charger ${c.portId}', () => _service.deleteCharger(c.chargerId)), icon: const Icon(Icons.delete_outline, size: 18)),
                            ]),
                          ],
                        ],
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  ]);

  Widget _auditTab() => Column(children: [
    Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(controller: _auditFilter, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Filter audit history...', prefixIcon: Icon(Icons.search))),
    ),
    Expanded(
      child: LoadView(
        future: _audits,
        onRetry: _reload,
        builder: (entries) {
          final q = _auditFilter.text.trim().toLowerCase();
          final list = entries.where((e) => '${e.entityType} ${e.changeType} ${e.oldValue ?? ''} ${e.newValue ?? ''}'.toLowerCase().contains(q)).toList();
          if (list.isEmpty) return const Center(child: Text('No audit entries recorded.'));
          String clip(String? v) => (v == null || v.isEmpty) ? '-' : (v.length > 140 ? '${v.substring(0, 140)}...' : v);
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final e = list[i];
              return Card(
                child: ListTile(
                  title: Text('${e.entityType} #${e.targetId ?? '-'} · ${e.changeType}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('When: ${formatDateTime(e.changedAt)} · Admin: ${e.adminLabel ?? 'System'}\nOld: ${clip(e.oldValue)}\nNew: ${clip(e.newValue)}'),
                ),
              );
            },
          );
        },
      ),
    ),
  ]);
}
