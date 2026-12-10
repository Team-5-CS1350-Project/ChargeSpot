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

enum StationSort { nearest, lowestPrice }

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
  StationSort? sort,
}) {
  final effectiveSort = sort ?? (sortByPrice ? StationSort.lowestPrice : StationSort.nearest);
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
    ..sort((a, b) => effectiveSort == StationSort.lowestPrice
        ? minMatching(a).compareTo(minMatching(b))
        : dist(a).compareTo(dist(b)));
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
  StreamSubscription<List<Map<String, dynamic>>>? chargersSub;
  bool _initialRealtimeReceived = false;
  bool _mapReady = false;
  LatLng? _pendingCenter;
  double _pendingZoom = 13.5;

  LatLng location = const LatLng(AppConfig.defaultLatitude, AppConfig.defaultLongitude);
  String? locationLabel;
  bool locating = false;
  int? selected;
  String? vehicleConnector, connector;
  bool map = true, availableOnly = false, compatibleOnly = true, favoritesOnly = false;
  StationSort sortMode = StationSort.nearest;
  double maxPrice = 10;

  @override
  void initState() {
    super.initState();
    _loadVehicle();
    timer = Timer.periodic(AppConfig.chargerStatusPollInterval, (_) => _pollRefresh());
    chargersSub = supabase
        .from('chargers')
        .stream(primaryKey: ['charger_id'])
        .listen(
          (_) {
            if (!_initialRealtimeReceived) {
              _initialRealtimeReceived = true;
              return;
            }
            _pollRefresh();
          },
          onError: (_) {},
        );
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
    chargersSub?.cancel();
    search.dispose();
    mapController.dispose();
    super.dispose();
  }

  LatLng _point(Station s) => LatLng(s.latitude, s.longitude);
  double _dist(Station s) => const Distance().as(LengthUnit.Kilometer, location, _point(s));

  int get _activeFilterCount =>
      (connector != null ? 1 : 0) +
      (availableOnly ? 1 : 0) +
      (favoritesOnly ? 1 : 0) +
      (maxPrice < 10 ? 1 : 0) +
      (!compatibleOnly ? 1 : 0);

  Future<void> _loadVehicle() async {
    try {
      final v = await AuthProfileService().getVehicles();
      if (mounted) setState(() => vehicleConnector = v.firstOrNull?.connectorType);
    } catch (_) {}
  }

  void _moveMap(LatLng pt, double zoom) {
    _pendingCenter = pt;
    _pendingZoom = zoom;
    if (!map || !_mapReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !map || !_mapReady) return;
      try {
        mapController.move(pt, zoom);
        _pendingCenter = null;
      } catch (_) {
        // Keep _pendingCenter for next ready frame.
      }
    });
  }

  void _setLocation(LatLng pt, {double zoom = 13.5, String? label}) {
    setState(() {
      location = pt;
      locationLabel = label;
      selected = null;
    });
    _moveMap(pt, zoom);
  }

  Future<void> _locate() async {
    if (locating) return;
    setState(() => locating = true);
    try {
      final p = await LocationAdapter().locate();
      if (!mounted) return;
      final detected = LatLng(p.latitude, p.longitude);
      _setLocation(
        detected,
        zoom: 14.0,
        label: tr(context, 'GPS', 'موقعي'),
      );
      notifyUser(
        context,
        tr(context, 'Location updated to your current position.', 'تم تحديث الخريطة إلى موقعك الحالي.'),
      );
    } catch (e) {
      if (!mounted) return;
      notifyUser(context, e);
      await _manualLocation();
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> _manualLocation() async {
    final areas = <(String, String, LatLng)>[
      ('Central Riyadh', 'وسط الرياض', const LatLng(24.7136, 46.6753)),
      ('North Riyadh', 'شمال الرياض', const LatLng(24.7947, 46.6391)),
      ('East Riyadh', 'شرق الرياض', const LatLng(24.7577, 46.7993)),
      ('West Riyadh', 'غرب الرياض', const LatLng(24.6592, 46.5778)),
    ];
    final choice = await showModalBottomSheet<(String, String, LatLng)>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(
              tr(ctx, 'Choose Location Manually', 'اختر المنطقة يدويًا'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          for (final e in areas)
            ListTile(
              leading: const Icon(Icons.location_on_outlined, color: orange),
              title: Text(tr(ctx, e.$1, e.$2)),
              onTap: () => Navigator.pop(ctx, e),
            ),
        ]),
      ),
    );
    if (choice != null && mounted) {
      _setLocation(choice.$3, zoom: 12.5, label: tr(context, choice.$1, choice.$2));
    }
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
              Row(children: [
                Expanded(child: Text(tr(ctx, 'Station Filters & Sort', 'الفلاتر والترتيب'), style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                TextButton(
                  onPressed: () => change(() {
                    connector = null;
                    maxPrice = 10;
                    compatibleOnly = true;
                    availableOnly = false;
                    favoritesOnly = false;
                    sortMode = StationSort.nearest;
                  }),
                  child: Text(tr(ctx, 'Reset', 'إعادة ضبط')),
                ),
              ]),
              const SizedBox(height: 12),
              Text(tr(ctx, 'Sort Stations By', 'ترتيب المحطات حسب'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<StationSort>(
                  segments: [
                    ButtonSegment(
                      value: StationSort.nearest,
                      icon: const Icon(Icons.near_me_outlined),
                      label: Text(tr(ctx, 'Nearest', 'الأقرب')),
                    ),
                    ButtonSegment(
                      value: StationSort.lowestPrice,
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(tr(ctx, 'Lowest Price', 'الأقل سعرًا')),
                    ),
                  ],
                  selected: {sortMode},
                  onSelectionChanged: (v) => change(() => sortMode = v.first),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: connector ?? '',
                decoration: InputDecoration(labelText: tr(ctx, 'Connector', 'نوع الموصل')),
                items: ['', ...kConnectors]
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.isEmpty ? tr(ctx, 'Any connector', 'أي موصل') : t)))
                    .toList(),
                onChanged: (t) => change(() => connector = t == '' ? null : t),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${tr(ctx, 'Max. price', 'الحد الأقصى للسعر')} · ${money(maxPrice, ctx)}/${kwhUnit(ctx)}'),
                subtitle: Slider(value: maxPrice, min: .5, max: 10, divisions: 19, onChanged: (v) => change(() => maxPrice = v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Compatible with my vehicle', 'متوافق مع مركبتي')),
                subtitle: Text(vehicleConnector ?? tr(ctx, 'Add a vehicle in Profile', 'أضف مركبة في حسابي')),
                value: compatibleOnly,
                onChanged: (v) => change(() => compatibleOnly = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Available now', 'متاح الآن')),
                value: availableOnly,
                onChanged: (v) => change(() => availableOnly = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Favorites only', 'المفضلة فقط')),
                value: favoritesOnly,
                onChanged: (v) => change(() => favoritesOnly = v),
              ),
              const SizedBox(height: 8),
              ChargeButton(tr(ctx, 'Show Stations', 'عرض المحطات'), () => Navigator.pop(ctx)),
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

  Widget _mapPill({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool active = false,
    bool busy = false,
  }) => Material(
    elevation: 3,
    shadowColor: const Color(0x30000000),
    color: active ? orange : Colors.white,
    shape: StadiumBorder(
      side: BorderSide(color: active ? orange : const Color(0xffe5d8cf)),
    ),
    child: InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (busy)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: active ? Colors.white : orange,
              ),
            )
          else
            Icon(icon, size: 17, color: active ? Colors.white : espresso),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : espresso,
            ),
          ),
        ]),
      ),
    ),
  );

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
        sort: sortMode,
      );
      final active = results.where((s) => s.stationId == selected).firstOrNull ?? results.firstOrNull;
      return Stack(children: [
        Positioned.fill(
          child: map
              ? FlutterMap(
                  mapController: mapController,
                  options: MapOptions(
                    initialCenter: location,
                    initialZoom: 12,
                    minZoom: 3,
                    maxZoom: 18,
                    onMapReady: () {
                      _mapReady = true;
                      if (_pendingCenter != null) {
                        final target = _pendingCenter!;
                        final z = _pendingZoom;
                        _pendingCenter = null;
                        mapController.move(target, z);
                      }
                    },
                  ),
                  children: [
                    TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'sa.chargespot.phone_app'),
                    MarkerLayer(markers: [
                      for (final s in results)
                        Marker(
                          point: _point(s),
                          width: 48,
                          height: 48,
                          child: IconButton.filled(
                            onPressed: () => setState(() => selected = s.stationId),
                            tooltip: s.name,
                            style: IconButton.styleFrom(
                              backgroundColor: s.stationId == active?.stationId ? espresso : orange,
                              foregroundColor: Colors.white,
                            ),
                            icon: const Icon(Icons.electric_bolt),
                          ),
                        ),
                      Marker(
                        point: location,
                        width: 34,
                        height: 34,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blue.withValues(alpha: .22),
                            border: Border.all(color: Colors.blue, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.blue.shade700,
                              border: Border.all(color: Colors.white, width: 2.5),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ],
                )
              : results.isEmpty
                  ? Center(child: Text(tr(context, 'No stations match your search.', 'لا توجد محطات تطابق بحثك.')))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 132, 16, 20),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _card(results[i]),
                    ),
        ),
        Positioned(
          left: 14,
          right: 14,
          top: 10,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Material(
                  elevation: 4,
                  shadowColor: const Color(0x28000000),
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white,
                  child: TextField(
                    controller: search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: tr(context, 'Search for a station…', 'ابحث عن محطة شحن…'),
                      prefixIcon: const Icon(Icons.search, color: orange),
                      suffixIcon: search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: tr(context, 'Clear search', 'مسح البحث'),
                              onPressed: () { search.clear(); setState(() {}); },
                              icon: const Icon(Icons.close, size: 18),
                            ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xffe9dcd3))),
                      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                elevation: 4,
                shadowColor: const Color(0x28000000),
                borderRadius: BorderRadius.circular(16),
                color: _activeFilterCount > 0 ? orange : Colors.white,
                child: InkWell(
                  onTap: _filters,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _activeFilterCount > 0 ? orange : const Color(0xffe9dcd3)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.tune, size: 20, color: _activeFilterCount > 0 ? Colors.white : espresso),
                      const SizedBox(width: 6),
                      Text(
                        _activeFilterCount > 0
                            ? '${tr(context, 'Filters', 'الفلاتر')} ($_activeFilterCount)'
                            : tr(context, 'Filters', 'الفلاتر'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _activeFilterCount > 0 ? Colors.white : espresso,
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _mapPill(
                  icon: map ? Icons.view_list_rounded : Icons.map_rounded,
                  label: map ? tr(context, 'List View', 'عرض القائمة') : tr(context, 'Map View', 'عرض الخريطة'),
                  active: !map,
                  onTap: () {
                    setState(() {
                      map = !map;
                      if (map) {
                        _mapReady = false;
                        _pendingCenter = location;
                      }
                    });
                  },
                ),
                const SizedBox(width: 8),
                _mapPill(
                  icon: Icons.my_location,
                  label: locating ? tr(context, 'Locating…', 'جارٍ التحديد…') : tr(context, 'My Location', 'موقعي'),
                  busy: locating,
                  onTap: locating ? null : _locate,
                ),
                const SizedBox(width: 8),
                _mapPill(
                  icon: Icons.place_outlined,
                  label: locationLabel ?? tr(context, 'Pick Area', 'اختر منطقة'),
                  onTap: _manualLocation,
                ),
                const SizedBox(width: 8),
                _mapPill(
                  icon: sortMode == StationSort.nearest ? Icons.near_me_outlined : Icons.payments_outlined,
                  label: sortMode == StationSort.nearest
                      ? tr(context, 'Sort: Nearest', 'الترتيب: الأقرب')
                      : tr(context, 'Sort: Lowest Price', 'الترتيب: الأقل سعرًا'),
                  active: true,
                  onTap: () => setState(() {
                    sortMode = sortMode == StationSort.nearest ? StationSort.lowestPrice : StationSort.nearest;
                  }),
                ),
                const SizedBox(width: 8),
                _mapPill(
                  icon: Icons.bolt,
                  label: tr(context, 'Available Now', 'متاح الآن'),
                  active: availableOnly,
                  onTap: () => setState(() => availableOnly = !availableOnly),
                ),
              ]),
            ),
          ]),
        ),
        if (map)
          Positioned(
            left: 14,
            right: 14,
            bottom: 9,
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (active != null)
                _card(active)
              else
                Surface(child: Text(tr(context, 'No stations match your search.', 'لا توجد محطات تطابق بحثك.'))),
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
          trailing: Text(distanceLabel(context, _dist(s)), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '$avail/${matched.length} ${tr(context, 'available', 'متاح')}${minPrice == null ? '' : ' · ${tr(context, 'From', 'من')} ${money(minPrice, context)}/${kwhUnit(context)}'}',
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: ChargeButton(tr(context, 'View Details', 'عرض التفاصيل'), () => _open(s)),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => openInGoogleMaps(
                context,
                latitude: s.latitude,
                longitude: s.longitude,
                label: s.name,
              ),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.directions_outlined),
              label: Text(tr(context, 'Maps', 'الخرائط')),
            ),
          ),
        ]),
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
  StreamSubscription<List<Map<String, dynamic>>>? chargersSub;

  @override
  void initState() {
    super.initState();
    _refreshStation();
    poll = Timer.periodic(AppConfig.chargerStatusPollInterval, (_) => _refreshStation());
    chargersSub = supabase
        .from('chargers')
        .stream(primaryKey: ['charger_id'])
        .eq('station_id', station.stationId)
        .listen((_) => _refreshStation(), onError: (_) {});
  }

  Future<void> _refreshStation() async {
    try {
      final fresh = (await StationService().getStations()).where((s) => s.stationId == station.stationId).firstOrNull;
      if (fresh != null && mounted) setState(() => station = fresh);
    } catch (_) {}
  }

  @override
  void dispose() {
    poll?.cancel();
    chargersSub?.cancel();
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
      if (!mounted) return;
      if (match == null) {
        throw StateError(tr(
          context,
          'Add a ${ch.connectorType} vehicle in Profile to charge here.',
          'أضف مركبة بموصل ${ch.connectorType} في حسابي للشحن هنا.',
        ));
      }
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
            PositionedDirectional(
              top: 8,
              start: 6,
              child: IconButton.filledTonal(
                tooltip: tr(context, 'Back', 'رجوع'),
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
              ),
            ),
            PositionedDirectional(
              top: 8,
              end: 6,
              child: IconButton.filledTonal(
                tooltip: tr(context, 'Favorite', 'المفضلة'),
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
            Text('${distanceLabel(context, widget.distanceKm)} · ${station.address}'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => openInGoogleMaps(
                  context,
                  latitude: station.latitude,
                  longitude: station.longitude,
                  label: station.name,
                ),
                icon: const Icon(Icons.map_outlined),
                label: Text(tr(context, 'Open in Google Maps', 'فتح الموقع في خرائط جوجل')),
              ),
            ),
            const SizedBox(height: 14),
            Surface(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                Text('${station.chargers.length} ${tr(context, 'Chargers', 'شواحن')}'),
                Text('${station.availableCount} ${tr(context, 'Available', 'متاح')}'),
              ]),
            ),
            const SizedBox(height: 16),
            Text(tr(context, 'Chargers', 'الشواحن'), style: Theme.of(context).textTheme.titleMedium?.copyWith(color: espresso, fontWeight: FontWeight.bold)),
            for (final c in station.chargers)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(c.portId, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('${c.currentType} · ${c.connectorType} · ${money(c.pricePerKWh, context)}/${kwhUnit(context)}'),
                trailing: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusBadge(c.isFlagged ? 'OutOfService' : c.status),
                  if (c.isAvailable)
                    TextButton(
                      onPressed: startingWalkIn ? null : () => _walkIn(c),
                      child: Text(tr(context, 'Charge Now', 'اشحن الآن')),
                    ),
                ]),
              ),
          ]),
        ),
      ]),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: ChargeButton(tr(context, 'Reserve a Charger', 'احجز شاحنًا'), station.chargers.isEmpty ? null : _reserve),
      ),
    ),
  );
}
