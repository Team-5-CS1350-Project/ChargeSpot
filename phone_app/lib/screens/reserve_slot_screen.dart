import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/models.dart';
import '../services/auth_profile_service.dart';
import '../services/reservation_service.dart';
import 'ui_helpers.dart';

class ReserveSlotScreen extends StatefulWidget {
  const ReserveSlotScreen({super.key, required this.station, this.existing});
  final Station station;
  final Reservation? existing;
  @override
  State<ReserveSlotScreen> createState() => _ReserveSlotScreenState();
}

class _ReserveSlotScreenState extends State<ReserveSlotScreen> {
  final auth = AuthProfileService();
  final service = ReservationService();
  late Future<List<Vehicle>> vehicles = auth.getVehicles();
  int? vehicleId, chargerId;
  int step = 0;
  DateTime? start;
  late Duration duration = widget.existing?.endTime.difference(widget.existing!.startTime) ?? const Duration(hours: 1);
  Reservation? result;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    chargerId = widget.existing?.chargerId;
    start = widget.existing?.startTime.toLocal();
  }

  Future<void> _save(Vehicle vehicle, Charger charger) async {
    final from = start!;
    if (!from.isAfter(DateTime.now())) {
      notifyUser(context, 'Choose a future time slot.');
      setState(() => step = 1);
      return;
    }
    setState(() => busy = true);
    try {
      final orig = widget.existing;
      final booking = orig == null
          ? await service.reserveSlot(chargerId: charger.chargerId, vehicleId: vehicle.vehicleId, start: from, end: from.add(duration))
          : await service.modifyReservation(reservationId: orig.reservationId, newChargerId: charger.chargerId, newStart: from, newEnd: from.add(duration));
      if (mounted) setState(() => result = booking);
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (result != null) {
      final b = result!;
      return PopScope<bool>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) { if (!didPop) Navigator.pop(context, true); },
        child: ConfirmationScreen(
          booking: b,
          stationName: widget.station.name,
          portId: widget.station.chargers.where((c) => c.chargerId == b.chargerId).firstOrNull?.portId,
          onDone: () => Navigator.pop(context, true),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: () {
          if (busy) return;
          if (step == 0) { Navigator.pop(context); } else { setState(() => step--); }
        }),
      ),
      body: LoadView(
        future: vehicles,
        onRetry: () => setState(() { vehicles = auth.getVehicles(); }),
        builder: (list) {
          final orig = widget.existing;
          final eligible = orig?.vehicleId == null ? list : list.where((v) => v.vehicleId == orig!.vehicleId).toList();
          final vehicle = eligible.where((v) => v.vehicleId == vehicleId).firstOrNull ?? eligible.firstOrNull;
          if (vehicle == null) {
            return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Add a compatible vehicle in Profile before reserving.', textAlign: TextAlign.center)));
          }
          final chargers = widget.station.chargers
              .where((c) => c.connectorType == vehicle.connectorType && c.status != 'OutOfService' && !c.isFlagged)
              .toList();
          final charger = chargers.where((c) => c.chargerId == chargerId).firstOrNull;
          final now = DateTime.now();
          final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
          final slots = List.generate(3, (i) => nextHour.add(Duration(hours: i)));

          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
                Text(orig == null ? 'Reserve a Charger' : 'Modify Reservation', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 18),
                Row(children: [
                  for (final (i, label) in ['Charger', 'Time', 'Confirm'].indexed)
                    Expanded(
                      child: Column(children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: step >= i ? orange : const Color(0xffeadfd7),
                          foregroundColor: step >= i ? Colors.white : espresso,
                          child: step > i ? const Icon(Icons.check, size: 16) : Text('${i + 1}'),
                        ),
                        const SizedBox(height: 6),
                        Text(label),
                      ]),
                    ),
                ]),
                const SizedBox(height: 24),
                Surface(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.ev_station, color: orange),
                    title: Text(widget.station.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(widget.station.address),
                  ),
                ),
                const SizedBox(height: 18),
                if (step == 0) ...[
                  DropdownButtonFormField<int>(
                    initialValue: vehicle.vehicleId,
                    decoration: const InputDecoration(labelText: 'Vehicle'),
                    items: eligible.map((v) => DropdownMenuItem(value: v.vehicleId, child: Text('${v.plateNumber} · ${v.connectorType}'))).toList(),
                    onChanged: orig?.vehicleId != null ? null : (id) => setState(() { vehicleId = id; chargerId = null; }),
                  ),
                  const SizedBox(height: 14),
                  const Text('Choose a Charger', style: TextStyle(fontWeight: FontWeight.bold)),
                  if (chargers.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 18), child: Text('No compatible chargers at this station.')),
                  for (final c in chargers)
                    _choice(
                      selected: c.chargerId == chargerId,
                      title: '${c.portId} · ${c.currentType} · ${c.connectorType}',
                      subtitle: '${money(c.pricePerKWh)}/kWh',
                      trailing: StatusBadge(c.status),
                      onTap: () => setState(() => chargerId = c.chargerId),
                    ),
                ],
                if (step == 1) ...[
                  const Text('Select Time', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  for (final s in slots)
                    _choice(
                      selected: s == start,
                      title: '${localDate(context, s)} · ${localTime(context, s)}',
                      subtitle: 'Ends at ${localTime(context, s.add(duration))}',
                      onTap: () => setState(() => start = s),
                    ),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await pickStart(context, start);
                      if (picked != null && mounted) setState(() => start = picked);
                    },
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(start == null ? 'Pick another date and time' : '${localDate(context, start!)} · ${localTime(context, start!)}'),
                  ),
                  DropdownButtonFormField<Duration>(
                    initialValue: duration,
                    decoration: const InputDecoration(labelText: 'Duration'),
                    items: {duration, const Duration(minutes: 30), const Duration(hours: 1), const Duration(hours: 2)}
                        .map((d) => DropdownMenuItem(value: d, child: Text('${d.inMinutes} minutes')))
                        .toList(),
                    onChanged: (d) { if (d != null) setState(() => duration = d); },
                  ),
                  const SizedBox(height: 12),
                  const Text('The selected time is checked when you confirm.'),
                ],
                if (step == 2 && charger != null && start != null)
                  Surface(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Reservation Summary', style: TextStyle(fontWeight: FontWeight.w900)),
                      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.ev_station_outlined), title: const Text('Charger'), trailing: Text(charger.portId)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: Text(localDate(context, start!)),
                        subtitle: Text('${localTime(context, start!)} – ${localTime(context, start!.add(duration))}'),
                      ),
                      ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.payments_outlined), title: const Text('Quoted Rate'), trailing: Text('${money(charger.pricePerKWh)}/kWh')),
                      const Divider(),
                      const Text('Check in within 15 minutes of the start time. Final cost is based on energy used.'),
                    ]),
                  ),
              ]),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChargeButton(
                  busy ? 'Confirming…' : (step == 2 ? 'Confirm Reservation' : 'Next'),
                  (step == 0 && charger == null) || (step == 1 && start == null) || busy
                      ? null
                      : () => step == 2 ? _save(vehicle, charger!) : setState(() => step++),
                  icon: step < 2 ? Icons.arrow_forward : null,
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _choice({required bool selected, required String title, required String subtitle, required VoidCallback onTap, Widget? trailing}) => Card(
    elevation: 0,
    color: selected ? const Color(0xffffe4cc) : Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: selected ? orange : const Color(0xffeadfd7))),
    child: ListTile(
      onTap: onTap,
      leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: selected ? orange : Colors.grey),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: trailing,
    ),
  );
}

class ConfirmationScreen extends StatelessWidget {
  const ConfirmationScreen({super.key, required this.booking, required this.onDone, this.stationName, this.portId});
  final Reservation booking;
  final VoidCallback onDone;
  final String? stationName, portId;

  Future<void> _addToCalendar(BuildContext context) async {
    String fmt(DateTime d) => '${d.toUtc().toIso8601String().split('.').first.replaceAll(RegExp(r'[-:]'), '')}Z';
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': 'ChargeSpot reservation',
      'dates': '${fmt(booking.startTime)}/${fmt(booking.endTime)}',
      'location': booking.stationName ?? stationName ?? '',
      'details': 'Charge your vehicle at ChargeSpot.',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && context.mounted) {
        notifyUser(context, 'Could not open Google Calendar.');
      }
    } catch (e) {
      if (context.mounted) notifyUser(context, e);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffd94705), orange, Color(0xffffe1cb)]),
      ),
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Align(alignment: Alignment.centerLeft, child: IconButton(onPressed: onDone, icon: const Icon(Icons.close, color: Colors.white))),
          const SizedBox(height: 24),
          const CircleAvatar(radius: 46, backgroundColor: Color(0x35ffffff), child: Icon(Icons.check_rounded, size: 58, color: Colors.white)),
          const SizedBox(height: 18),
          const Text('Reservation Confirmed!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text('Your charger has been reserved successfully.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white)),
          const SizedBox(height: 25),
          Surface(
            child: Column(children: [
              BookingCode(reference: booking.bookingReference),
              const SizedBox(height: 12),
              Text(booking.stationName ?? stationName ?? 'Reserved station', style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${booking.portId ?? portId ?? 'Charger'} · ${localDate(context, booking.startTime)}'),
              Text('${localTime(context, booking.startTime)} – ${localTime(context, booking.endTime)}'),
              Text('Check in by ${localTime(context, booking.checkInDeadline)}'),
            ]),
          ),
          const SizedBox(height: 18),
          FilledButton.tonalIcon(onPressed: () => _addToCalendar(context), icon: const Icon(Icons.calendar_today_outlined), label: const Text('Add to Calendar')),
          FilledButton.tonalIcon(onPressed: onDone, icon: const Icon(Icons.receipt_long_outlined), label: const Text('View My Bookings')),
        ]),
      ),
    ),
  );
}

class BookingCode extends StatelessWidget {
  const BookingCode({super.key, required this.reference});
  final String reference;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Semantics(label: 'Booking QR code', child: QrImageView(data: reference, size: 120, backgroundColor: Colors.white)),
    TextButton.icon(
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: reference));
        if (context.mounted) notifyUser(context, 'Booking reference copied.');
      },
      icon: const Icon(Icons.copy_outlined, size: 17),
      label: Text(reference),
    ),
  ]);
}
