import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../data/models.dart';
import '../data/location_adapter.dart';
import '../services/auth_profile_service.dart';
import '../services/station_service.dart';
import 'reserve_slot_screen.dart';
import 'ui_helpers.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key, required this.onBooked});
  final VoidCallback onBooked;
  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  final stationService = StationService();
  final search = TextEditingController();
  late Future<List<Station>> stations;
  Timer? timer;
  LatLng location = const LatLng(24.7136, 46.6753);
  final mapController = MapController();
  int? selected;
  bool map = true;
  bool sortByPrice = false;
  bool availableOnly = false;
  bool compatibleOnly = true;
  String? vehicleConnector;
  bool favoritesOnly = false;
  String? connector;
  double maxPrice = 10;

  @override
  void initState() {
    super.initState();
    stations = stationService.getStations();
    loadVehicle();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  void refresh() => setState(() => stations = stationService.getStations());

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    mapController.dispose();
    super.dispose();
  }

  double distance(Station station) =>
      const Distance().as(LengthUnit.Kilometer, location, point(station));
  LatLng point(Station station) => LatLng(station.latitude, station.longitude);

  Future<void> filters() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, modalSet) {
        void change(VoidCallback action) {
          setState(action);
          modalSet(() {});
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Station Filters',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                DropdownButtonFormField<String>(
                  initialValue: connector ?? '',
                  decoration: const InputDecoration(labelText: 'Connector'),
                  items: ['', ...kConnectors]
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(type.isEmpty ? 'Any connector' : type),
                        ),
                      )
                      .toList(),
                  onChanged: (type) =>
                      change(() => connector = type == '' ? null : type),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Max. price · ${money(maxPrice)}/kWh'),
                  subtitle: Slider(
                    value: maxPrice,
                    min: .5,
                    max: 10,
                    divisions: 19,
                    onChanged: (value) => change(() => maxPrice = value),
                  ),
                ),
                SwitchListTile(
                  title: const Text('Compatible with my vehicle'),
                  subtitle: vehicleConnector == null
                      ? const Text('Add a vehicle in Profile')
                      : Text(vehicleConnector!),
                  value: compatibleOnly,
                  onChanged: (value) => change(() => compatibleOnly = value),
                ),
                SwitchListTile(
                  title: const Text('Available now'),
                  value: availableOnly,
                  onChanged: (value) => change(() => availableOnly = value),
                ),
                SwitchListTile(
                  title: const Text('Favorites only'),
                  value: favoritesOnly,
                  onChanged: (value) => change(() => favoritesOnly = value),
                ),
                SwitchListTile(
                  title: const Text('Sort by lowest price'),
                  value: sortByPrice,
                  onChanged: (value) => change(() => sortByPrice = value),
                ),
                ChargeButton('Show Stations', () => Navigator.pop(context)),
              ],
            ),
          ),
        );
      },
    ),
  );

  Future<void> loadVehicle() async {
    try {
      final vehicles = await AuthProfileService().getVehicles();
      if (mounted) {
        setState(() => vehicleConnector = vehicles.firstOrNull?.connectorType);
      }
    } catch (_) {
      // Station browsing remains available without a saved vehicle.
    }
  }

  Future<void> locate() async {
    try {
      final position = await LocationAdapter().locate();
      if (!mounted) return;
      setLocation(LatLng(position.latitude, position.longitude));
    } catch (error) {
      if (!mounted) return;
      notifyUser(context, error);
      await manualLocation();
    }
  }

  void setLocation(LatLng point) {
    setState(() => location = point);
    if (map) mapController.move(location, 11);
  }

  Future<void> manualLocation() async {
    final choice = await showModalBottomSheet<LatLng>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Choose Location Manually')),
            for (final area in const {
              'Central Riyadh': LatLng(24.7136, 46.6753),
              'North Riyadh': LatLng(24.7947, 46.6391),
              'East Riyadh': LatLng(24.7577, 46.7993),
              'West Riyadh': LatLng(24.6592, 46.5778),
            }.entries)
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(area.key),
                onTap: () => Navigator.pop(context, area.value),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setLocation(choice);
  }

  Future<void> open(Station station) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => StationDetails(
          station: station,
          distanceKm: distance(station),
          onBooked: widget.onBooked,
        ),
      ),
    );
    if (mounted) refresh();
  }

  @override
  Widget build(BuildContext context) => LoadView(
    future: stations,
    onRetry: refresh,
    builder: (loaded) {
      final query = search.text.trim().toLowerCase();
      final results =
          loaded
              .where(
                (station) =>
                    '${station.name} ${station.address}'.toLowerCase().contains(
                      query,
                    ) &&
                    (!favoritesOnly || station.isFavorite) &&
                    station.chargers.any(
                      (charger) =>
                          (connector == null ||
                              charger.connectorType == connector) &&
                          (!availableOnly || charger.isAvailable) &&
                          (!compatibleOnly ||
                              vehicleConnector == null ||
                              charger.connectorType == vehicleConnector) &&
                          charger.pricePerKWh <= maxPrice,
                    ),
              )
              .toList()
            ..sort(
              (a, b) => sortByPrice
                  ? (a.minPrice ?? double.infinity).compareTo(
                      b.minPrice ?? double.infinity,
                    )
                  : distance(a).compareTo(distance(b)),
            );
      final active =
          results
              .where((station) => station.stationId == selected)
              .firstOrNull ??
          results.firstOrNull;
      return Stack(
        children: [
          Positioned.fill(
            child: map
                ? FlutterMap(
                    mapController: mapController,
                    options: MapOptions(
                      initialCenter: location,
                      initialZoom: 11,
                      minZoom: 3,
                      maxZoom: 18,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'sa.chargespot.phone_app',
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: location,
                            child: const Icon(
                              Icons.my_location,
                              color: Colors.blue,
                            ),
                          ),
                          for (final station in results)
                            Marker(
                              point: point(station),
                              width: 46,
                              height: 46,
                              child: IconButton.filled(
                                onPressed: () => setState(
                                  () => selected = station.stationId,
                                ),
                                tooltip: station.name,
                                style: IconButton.styleFrom(
                                  backgroundColor: orange,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.electric_bolt),
                              ),
                            ),
                        ],
                      ),
                    ],
                  )
                : results.isEmpty
                ? const Center(child: Text('No stations match your search.'))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 120, 16, 20),
                    itemCount: results.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) =>
                        stationCard(results[index]),
                  ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 10,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: search,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          hintText: 'Search for a station…',
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Filters',
                      onPressed: filters,
                      icon: const Icon(Icons.tune),
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Use my location',
                      onPressed: locate,
                      icon: const Icon(Icons.my_location),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Choose location manually',
                      onPressed: manualLocation,
                      icon: const Icon(Icons.place_outlined),
                    ),
                    IconButton.filledTonal(
                      tooltip: map ? 'List view' : 'Map view',
                      onPressed: () => setState(() => map = !map),
                      icon: Icon(
                        map ? Icons.layers_outlined : Icons.map_outlined,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (map)
            Positioned(
              left: 14,
              right: 14,
              bottom: 9,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (active != null)
                    stationCard(active)
                  else
                    const Surface(
                      child: Text('No stations match your search.'),
                    ),
                  const ColoredBox(
                    color: Colors.white,
                    child: Text(
                      ' © OpenStreetMap contributors ',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget stationCard(Station station) => Surface(
    child: Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const StationIcon(),
          title: Text(
            station.name,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          trailing: Text('${distance(station).toStringAsFixed(1)} km'),
          subtitle: Text(
            '${station.availableCount}/${station.chargers.length} available'
            '${station.minPrice == null ? '' : ' · From ${money(station.minPrice!)}/kWh'}',
          ),
        ),
        const SizedBox(height: 8),
        ChargeButton('View Details', () => open(station)),
      ],
    ),
  );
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
  const StationDetails({
    super.key,
    required this.station,
    required this.distanceKm,
    required this.onBooked,
  });
  final Station station;
  final double distanceKm;
  final VoidCallback onBooked;
  @override
  State<StationDetails> createState() => _StationDetailsState();
}

class _StationDetailsState extends State<StationDetails> {
  late bool favorite = widget.station.isFavorite;
  bool savingFavorite = false;

  Future<void> markFavorite() async {
    setState(() => savingFavorite = true);
    try {
      await StationService().setFavorite(widget.station.stationId, !favorite);
      if (mounted) setState(() => favorite = !favorite);
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => savingFavorite = false);
    }
  }

  Future<void> reserve() async {
    final booked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => ReserveSlotScreen(station: widget.station),
      ),
    );
    if (booked == true && mounted) {
      Navigator.pop(context);
      widget.onBooked();
    }
  }

  @override
  Widget build(BuildContext context) {
    final station = widget.station;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          children: [
            SizedBox(
              height: 215,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/station.jpg',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                  Positioned(
                    top: 8,
                    left: 6,
                    child: IconButton.filledTonal(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 6,
                    child: IconButton.filledTonal(
                      tooltip: 'Favorite',
                      onPressed: savingFavorite ? null : markFavorite,
                      icon: Icon(
                        favorite ? Icons.favorite : Icons.favorite_border,
                        color: orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const StationIcon(),
                  const SizedBox(height: 8),
                  Text(
                    station.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    '${widget.distanceKm.toStringAsFixed(1)} km · ${station.address}',
                  ),
                  const SizedBox(height: 16),
                  Surface(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Text('${station.chargers.length} Chargers'),
                        Text('${station.availableCount} Available'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Chargers',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: espresso,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final charger in station.chargers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        charger.portId,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${charger.currentType} · ${charger.connectorType} · ${money(charger.pricePerKWh)}/kWh',
                      ),
                      trailing: StatusBadge(
                        charger.isFlagged ? 'OutOfService' : charger.status,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: ChargeButton(
            'Reserve a Charger',
            station.chargers.isEmpty ? null : reserve,
          ),
        ),
      ),
    );
  }
}
