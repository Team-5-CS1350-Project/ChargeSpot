import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../data/location_adapter.dart';
import '../data/models.dart';
import '../data/supabase_client.dart';
import '../services/auth_profile_service.dart';
import '../services/charging_billing_service.dart';
import '../services/station_service.dart';
import 'reserve_slot_screen.dart';
import 'ui_helpers.dart';

/// Pure filter & sort logic for station discovery [SRC-1, SRC-4, SRC-5, SRC-6].
List<Station> filterAndSortStations(
  List<Station> loaded, {
  required LatLng origin,
  String query = '',
  String? connector,
  String? vehicleConnector,
  bool compatibleOnly = true,
  bool availableOnly = false,
  bool favoritesOnly = false,
  double maxPrice = 10,
  bool sortByPrice = false,
}) {
  final q = query.trim().toLowerCase();
  bool match(Charger c) =>
      (connector == null || c.connectorType == connector) &&
      (!availableOnly || c.isAvailable) &&
      (!compatibleOnly || vehicleConnector == null || c.connectorType == vehicleConnector) &&
      c.pricePerKWh <= maxPrice;
  double minMatching(Station s) {
    final p = s.chargers.where(match).map((c) => c.pricePerKWh);
    return p.isEmpty ? double.infinity : p.reduce((a, b) => a < b ? a : b);
  }
  double dist(Station s) => const Distance().as(LengthUnit.Kilometer, origin, LatLng(s.latitude, s.longitude));

  return loaded
      .where((s) => '${s.name} ${s.address}'.toLowerCase().contains(q) && (!favoritesOnly || s.isFavorite) && s.chargers.any(match))
      .toList()
    ..sort((a, b) => sortByPrice ? minMatching(a).compareTo(minMatching(b)) : dist(a).compareTo(dist(b)));
}

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key, required this.onBooked, required this.onWalkInStarted, this.refreshTick = 0});
  final VoidCallback onBooked, onWalkInStarted;
  final int refreshTick;
  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final stationService = StationService();
  final search = TextEditingController();
  final mapController = MapController();
  late Future<List<Station>> stations = stationService.getStations();
  Timer? timer;
  LatLng location = const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude);
  int? selected;
  String? vehicleConnector, connector;
  bool map = true, sortByPrice = false, availableOnly = false, compatibleOnly = true, favoritesOnly = false;
  double maxPrice = 10;

  @override
  void initState() {
    super.initState();
    _loadVehicle();
    timer = Timer.periodic(AppConfig.chargerStatusPollInterval, (_) => _pollRefresh());
  }

  @override
  void didUpdateWidget(covariant StationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshTick != oldWidget.refreshTick) {
      _loadVehicle();
      _refresh();
    }
  }

  void _refresh() {
    if (!mounted) return;
    setState(() { stations = stationService.getStations(); });
  }

  Future<void> _pollRefresh() async {
    try {
      final fresh = await stationService.getStations();
      if (mounted) setState(() { stations = Future.value(fresh); });
    } catch (_) {
      // Keep the currently displayed stations during transient offline blips.
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    mapController.dispose();
    super.dispose();
  }

  LatLng _point(Station s) => LatLng(s.latitude, s.longitude);
  double _dist(Station s) => const Distance().as(LengthUnit.Kilometer, location, _point(s));

  Future<void> _loadVehicle() async {
    try {
      final v = await AuthProfileService().getVehicles();
      if (mounted) setState(() => vehicleConnector = v.firstOrNull?.connectorType);
    } catch (_) {}
  }

  void _setLocation(LatLng pt) {
    setState(() => location = pt);
    if (map) {
      try {
        mapController.move(location, 11);
      } catch (_) {
        // Ignore if FlutterMap has not attached its controller yet.
      }
    }
  }

  Future<void> _locate() async {
    try {
      final p = await LocationAdapter().locate();
      if (mounted) _setLocation(LatLng(p.latitude, p.longitude));
    } catch (e) {
      if (!mounted) return;
      notifyUser(context, e);
      await _manualLocation();
    }
  }

  Future<void> _manualLocation() async {
    const areas = {
      'Central Riyadh': LatLng(24.7136, 46.6753),
      'North Riyadh': LatLng(24.7947, 46.6391),
      'East Riyadh': LatLng(24.7577, 46.7993),
      'West Riyadh': LatLng(24.6592, 46.5778),
    };
    final choice = await showModalBottomSheet<LatLng>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(title: Text('Choose Location Manually')),
          for (final e in areas.entries)
            ListTile(leading: const Icon(Icons.location_on_outlined), title: Text(e.key), onTap: () => Navigator.pop(ctx, e.value)),
        ]),
      ),
    );
    if (choice != null && mounted) _setLocation(choice);
  }

  Future<void> _filters() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, modalSet) {
        void change(VoidCallback fn) { setState(fn); modalSet(() {}); }
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Station Filters', style: Theme.of(ctx).textTheme.titleLarge),
              DropdownButtonFormField<String>(
                initialValue: connector ?? '',
                decoration: const InputDecoration(labelText: 'Connector'),
                items: ['', ...kConnectors].map((t) => DropdownMenuItem(value: t, child: Text(t.isEmpty ? 'Any connector' : t))).toList(),
                onChanged: (t) => change(() => connector = t == '' ? null : t),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Max. price · ${money(maxPrice)}/kWh'),
                subtitle: Slider(value: maxPrice, min: .5, max: 10, divisions: 19, onChanged: (v) => change(() => maxPrice = v)),
              ),
              SwitchListTile(
                title: const Text('Compatible with my vehicle'),
                subtitle: Text(vehicleConnector ?? 'Add a vehicle in Profile'),
                value: compatibleOnly,
                onChanged: (v) => change(() => compatibleOnly = v),
              ),
              SwitchListTile(title: const Text('Available now'), value: availableOnly, onChanged: (v) => change(() => availableOnly = v)),
              SwitchListTile(title: const Text('Favorites only'), value: favoritesOnly, onChanged: (v) => change(() => favoritesOnly = v)),
              SwitchListTile(title: const Text('Sort by lowest price'), value: sortByPrice, onChanged: (v) => change(() => sortByPrice = v)),
              ChargeButton('Show Stations', () => Navigator.pop(ctx)),
            ]),
          ),
        );
      },
    ),
  );

  Future<void> _open(Station s) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => StationDetails(station: s, distanceKm: _dist(s), onBooked: widget.onBooked, onWalkInStarted: widget.onWalkInStarted)),
    );
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) => LoadView(
    future: stations,
    onRetry: _refresh,
    builder: (loaded) {
      final results = filterAndSortStations(
        loaded,
        origin: location,
        query: search.text,
        connector: connector,
        vehicleConnector: vehicleConnector,
        compatibleOnly: compatibleOnly,
        availableOnly: availableOnly,
        favoritesOnly: favoritesOnly,
        maxPrice: maxPrice,
        sortByPrice: sortByPrice,
      );
      final active = results.where((s) => s.stationId == selected).firstOrNull ?? results.firstOrNull;
      return Stack(children: [
        Positioned.fill(
          child: map
              ? FlutterMap(
                  mapController: mapController,
                  options: MapOptions(initialCenter: location, initialZoom: 11, minZoom: 3, maxZoom: 18),
                  children: [
                    TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'sa.chargespot.phone_app'),
                    MarkerLayer(markers: [
                      Marker(point: location, child: const Icon(Icons.my_location, color: Colors.blue)),
                      for (final s in results)
                        Marker(
                          point: _point(s),
                          width: 46,
                          height: 46,
                          child: IconButton.filled(
                            onPressed: () => setState(() => selected = s.stationId),
                            tooltip: s.name,
                            style: IconButton.styleFrom(backgroundColor: orange, foregroundColor: Colors.white),
                            icon: const Icon(Icons.electric_bolt),
                          ),
                        ),
                    ]),
                  ],
                )
              : results.isEmpty
                  ? const Center(child: Text('No stations match your search.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 120, 16, 20),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _card(results[i]),
                    ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 10,
          child: Column(children: [
            Row(children: [
              Expanded(child: TextField(controller: search, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: tr(context, 'Search for a station…', 'ابحث عن محطة شحن…'), prefixIcon: const Icon(Icons.search)))),
              IconButton.filledTonal(tooltip: tr(context, 'Filters', 'الفلاتر'), onPressed: _filters, icon: const Icon(Icons.tune)),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              IconButton.filledTonal(tooltip: 'Use my location', onPressed: _locate, icon: const Icon(Icons.my_location)),
              IconButton.filledTonal(tooltip: 'Choose location manually', onPressed: _manualLocation, icon: const Icon(Icons.place_outlined)),
              IconButton.filledTonal(tooltip: map ? 'List view' : 'Map view', onPressed: () => setState(() => map = !map), icon: Icon(map ? Icons.layers_outlined : Icons.map_outlined)),
            ]),
          ]),
        ),
        if (map)
          Positioned(
            left: 14,
            right: 14,
            bottom: 9,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (active != null) _card(active) else const Surface(child: Text('No stations match your search.')),
              const ColoredBox(color: Colors.white, child: Text(' © OpenStreetMap contributors ', style: TextStyle(fontSize: 10))),
            ]),
          ),
      ]);
    },
  );

  List<Charger> _matchingChargers(Station s) {
    final matched = s.chargers
        .where((c) =>
            (connector == null || c.connectorType == connector) &&
            (!availableOnly || c.isAvailable) &&
            (!compatibleOnly || vehicleConnector == null || c.connectorType == vehicleConnector) &&
            c.pricePerKWh <= maxPrice)
        .toList();
    return matched.isEmpty ? s.chargers : matched;
  }

  Widget _card(Station s) {
    final matched = _matchingChargers(s);
    final avail = matched.where((c) => c.isAvailable).length;
    final minPrice = matched.isEmpty
        ? null
        : matched.map((c) => c.pricePerKWh).reduce((a, b) => a < b ? a : b);
    return Surface(
      child: Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const StationIcon(),
          title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
          trailing: Text('${_dist(s).toStringAsFixed(1)} km'),
          subtitle: Text('$avail/${matched.length} ${tr(context, 'available', 'متاح')}${minPrice == null ? '' : ' · ${tr(context, 'From', 'من')} ${money(minPrice)}/kWh'}'),
        ),
        const SizedBox(height: 8),
        ChargeButton(tr(context, 'View Details', 'عرض التفاصيل'), () => _open(s)),
      ]),
    );
  }
}

class StationIcon extends StatelessWidget {
  const StationIcon({super.key});
  @override
  Widget build(BuildContext context) => const CircleAvatar(
    backgroundColor: Color(0xffffead6),
    foregroundColor: Color(0xffdb4400),
    child: Icon(Icons.ev_station_outlined),
  );
}

class StationDetails extends StatefulWidget {
  const StationDetails({super.key, required this.station, required this.distanceKm, required this.onBooked, required this.onWalkInStarted});
  final Station station;
  final double distanceKm;
  final VoidCallback onBooked, onWalkInStarted;
  @override
  State<StationDetails> createState() => _StationDetailsState();
}

class _StationDetailsState extends State<StationDetails> {
  late Station station = widget.station;
  late bool favorite = widget.station.isFavorite;
  bool savingFavorite = false, startingWalkIn = false;
  Timer? poll;

  @override
  void initState() {
    super.initState();
    poll = Timer.periodic(AppConfig.chargerStatusPollInterval, (_) async {
      try {
        final fresh = (await StationService().getStations()).where((s) => s.stationId == station.stationId).firstOrNull;
        if (fresh != null && mounted) setState(() => station = fresh);
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Future<void> _toggleFav() async {
    setState(() => savingFavorite = true);
    try {
      await StationService().setFavorite(station.stationId, !favorite);
      if (mounted) setState(() => favorite = !favorite);
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => savingFavorite = false);
    }
  }

  Future<void> _reserve() async {
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ReserveSlotScreen(station: station)));
    if (ok == true && mounted) { Navigator.pop(context); widget.onBooked(); }
  }

  Future<void> _walkIn(Charger ch) async {
    if (startingWalkIn) return;
    setState(() => startingWalkIn = true);
    try {
      final match = (await AuthProfileService().getVehicles()).where((v) => v.connectorType == ch.connectorType).firstOrNull;
      if (match == null) throw StateError('Add a ${ch.connectorType} vehicle in Profile to charge here.');
      await ChargingBillingService().startWalkIn(chargerId: ch.chargerId, vehicleId: match.vehicleId);
      if (!mounted) return;
      Navigator.pop(context);
      widget.onWalkInStarted();
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => startingWalkIn = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(children: [
        SizedBox(
          height: 215,
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/station.jpg', fit: BoxFit.cover, excludeFromSemantics: true),
            Positioned(top: 8, left: 6, child: IconButton.filledTonal(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))),
            Positioned(
              top: 8,
              right: 6,
              child: IconButton.filledTonal(
                tooltip: 'Favorite',
                onPressed: savingFavorite ? null : _toggleFav,
                icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: orange),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const StationIcon(),
            const SizedBox(height: 8),
            Text(station.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            Text('${widget.distanceKm.toStringAsFixed(1)} km · ${station.address}'),
            const SizedBox(height: 16),
            Surface(child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [Text('${station.chargers.length} Chargers'), Text('${station.availableCount} Available')])),
            const SizedBox(height: 16),
            Text('Chargers', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: espresso, fontWeight: FontWeight.bold)),
            for (final c in station.chargers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(c.portId, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${c.currentType} · ${c.connectorType} · ${money(c.pricePerKWh)}/kWh'),
                trailing: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusBadge(c.isFlagged ? 'OutOfService' : c.status),
                  if (c.isAvailable) TextButton(onPressed: startingWalkIn ? null : () => _walkIn(c), child: const Text('Charge Now')),
                ]),
              ),
          ]),
        ),
      ]),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(padding: const EdgeInsets.all(14), child: ChargeButton('Reserve a Charger', station.chargers.isEmpty ? null : _reserve)),
    ),
  );
}
