import 'dart:async';
import 'package:flutter/material.dart';
import '../data/models.dart';
import '../services/reservation_service.dart';
import '../services/station_service.dart';
import 'reserve_slot_screen.dart';
import 'ui_helpers.dart';

class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key, required this.onCheckIn});
  final ValueChanged<String> onCheckIn;
  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  final service = ReservationService();
  late Future<List<Reservation>> bookings;
  Timer? timer;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    bookings = service.getUpcomingReservations();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void refresh() =>
      setState(() => bookings = service.getUpcomingReservations());

  Future<void> cancel(Reservation booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel reservation?'),
        content: const Text('This will release the reserved time slot.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await perform(() => service.cancelReservation(booking.reservationId));
  }

  Future<void> modify(Reservation booking) => perform(() async {
    final stations = await StationService().getStations();
    if (!mounted) return;
    final station = stations
        .where(
          (item) => item.chargers.any(
            (charger) => charger.chargerId == booking.chargerId,
          ),
        )
        .firstOrNull;
    if (station == null) {
      throw StateError('The original station is no longer available.');
    }
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReserveSlotScreen(station: station, existing: booking),
      ),
    );
  });

  Future<void> perform(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) refresh();
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'My Bookings',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Refresh bookings',
              onPressed: refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
      Expanded(
        child: LoadView(
          future: bookings,
          onRetry: refresh,
          builder: (items) => items.isEmpty
              ? const Center(child: Text('No upcoming bookings.'))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) => card(items[index]),
                ),
        ),
      ),
    ],
  );

  Widget card(Reservation booking) {
    final now = DateTime.now();
    final confirmed = booking.status == 'Confirmed';
    final upcoming = confirmed && booking.startTime.isAfter(now);
    final checkIn =
        confirmed &&
        !upcoming &&
        now.isBefore(booking.checkInDeadline) &&
        now.isBefore(booking.endTime);
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.ev_station, color: orange),
            title: Text(
              booking.stationName ?? 'Charging Station',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${booking.portId ?? 'Charger'} · ${localDate(context, booking.startTime)}\n'
              '${localTime(context, booking.startTime)} – ${localTime(context, booking.endTime)}',
            ),
            trailing: StatusBadge(booking.status),
          ),
          Text(
            upcoming
                ? 'Starts in ${booking.startTime.difference(now).inMinutes + 1} min'
                : 'Check-in deadline · ${localTime(context, booking.checkInDeadline)}',
          ),
          Wrap(
            spacing: 4,
            children: [
              TextButton.icon(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  builder: (_) => SafeArea(
                    child: Center(
                      heightFactor: 1.1,
                      child: BookingCode(reference: booking.bookingReference),
                    ),
                  ),
                ),
                icon: const Icon(Icons.qr_code_2),
                label: const Text('Show QR'),
              ),
              if (upcoming) ...[
                TextButton(
                  onPressed: busy ? null : () => modify(booking),
                  child: const Text('Modify'),
                ),
                TextButton(
                  onPressed: busy ? null : () => cancel(booking),
                  child: const Text('Cancel'),
                ),
              ],
            ],
          ),
          if (checkIn || booking.status == 'CheckedIn')
            ChargeButton(
              checkIn ? 'Check In' : 'View Charging',
              () => widget.onCheckIn(checkIn ? booking.bookingReference : ''),
            ),
        ],
      ),
    );
  }
}
