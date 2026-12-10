import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../services/reservation_service.dart';
import '../services/station_service.dart';
import 'reserve_slot_screen.dart';
import 'ui_helpers.dart';

/// Builds a reminder message when a booking is near start or check-in deadline [RSV-7].
String? buildReservationReminder(List<Reservation> bookings, DateTime now, int leadMinutes) {
  for (final b in bookings) {
    if (b.status != 'Confirmed') continue;
    final toStart = b.startTime.difference(now).inMinutes;
    final toDeadline = b.checkInDeadline.difference(now).inMinutes;
    if (toStart <= 0 && toDeadline >= 0) {
      return 'Check in now for ${b.stationName ?? b.bookingReference} — ${toDeadline + 1} min left before grace period ends.';
    }
    if (toStart > 0 && toStart <= leadMinutes) {
      return 'Upcoming reservation at ${b.stationName ?? b.bookingReference} starts in $toStart min.';
    }
  }
  return null;
}

class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key, required this.onCheckIn});
  final ValueChanged<String> onCheckIn;
  @override
  State<MyReservationsScreen> createState() => _MyReservationsScreenState();
}

class _MyReservationsScreenState extends State<MyReservationsScreen> {
  final service = ReservationService();
  late Future<List<Reservation>> bookings = service.getUpcomingReservations();
  Timer? timer;
  bool busy = false;
  int reminderMinutes = 30;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => _pollRefresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() { bookings = service.getUpcomingReservations(); });
  }

  Future<void> _pollRefresh() async {
    try {
      final fresh = await service.getUpcomingReservations();
      if (mounted) setState(() { bookings = Future.value(fresh); });
    } catch (_) {
      // Keep the currently displayed bookings during transient offline blips.
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    setState(() => busy = true);
    try {
      await action();
      if (mounted) _refresh();
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _cancel(Reservation b) async {
    final ok = await confirmDialog(
      context,
      'Cancel reservation?',
      body: 'This will release the reserved time slot.',
      cancel: 'Keep Booking',
      confirm: 'Cancel Booking',
    );
    if (ok && mounted) await _perform(() => service.cancelReservation(b.reservationId));
  }

  Future<void> _modify(Reservation b) => _perform(() async {
    final station = (await StationService().getStations())
        .where((s) => s.chargers.any((c) => c.chargerId == b.chargerId))
        .firstOrNull;
    if (!mounted) return;
    if (station == null) throw StateError('The original station is no longer available.');
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ReserveSlotScreen(station: station, existing: b)));
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
      child: Row(children: [
        Expanded(child: Text('My Bookings', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900))),
        PopupMenuButton<int>(
          tooltip: 'Reminder time',
          icon: const Icon(Icons.notifications_active_outlined),
          onSelected: (m) => setState(() => reminderMinutes = m),
          itemBuilder: (_) => [
            for (final m in const [15, 30, 60]) CheckedPopupMenuItem(value: m, checked: reminderMinutes == m, child: Text('Remind $m min before')),
          ],
        ),
        IconButton(tooltip: 'Refresh bookings', onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
    ),
    Expanded(
      child: LoadView(
        future: bookings,
        onRetry: _refresh,
        builder: (items) {
          if (items.isEmpty) return const Center(child: Text('No upcoming bookings.'));
          final alert = buildReservationReminder(items, DateTime.now(), reminderMinutes);
          return ListView(padding: const EdgeInsets.all(16), children: [
            if (alert != null) ...[
              Surface(
                child: Row(children: [
                  const Icon(Icons.notifications_active, color: orange),
                  const SizedBox(width: 10),
                  Expanded(child: Text(alert, style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
              const SizedBox(height: 12),
            ],
            for (var i = 0; i < items.length; i++) ...[
              _card(items[i]),
              if (i + 1 < items.length) const SizedBox(height: 12),
            ],
          ]);
        },
      ),
    ),
  ]);

  Widget _card(Reservation b) {
    final now = DateTime.now(), confirmed = b.status == 'Confirmed';
    final upcoming = confirmed && b.startTime.isAfter(now);
    final checkIn = confirmed && !now.isBefore(b.startTime.subtract(const Duration(minutes: 10))) && now.isBefore(b.checkInDeadline) && now.isBefore(b.endTime);
    return Surface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.ev_station, color: orange),
          title: Text(b.stationName ?? 'Charging Station', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${b.portId ?? 'Charger'} · ${localDate(context, b.startTime)}\n${localTime(context, b.startTime)} – ${localTime(context, b.endTime)}'),
          trailing: StatusBadge(b.status),
        ),
        Text(upcoming ? 'Starts in ${b.startTime.difference(now).inMinutes + 1} min' : 'Check-in deadline · ${localTime(context, b.checkInDeadline)}'),
        Wrap(spacing: 4, children: [
          TextButton.icon(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => SafeArea(child: Center(heightFactor: 1.1, child: BookingCode(reference: b.bookingReference))),
            ),
            icon: const Icon(Icons.qr_code_2),
            label: const Text('Show QR'),
          ),
          if (upcoming) ...[
            TextButton(onPressed: busy ? null : () => _modify(b), child: const Text('Modify')),
            TextButton(onPressed: busy ? null : () => _cancel(b), child: const Text('Cancel')),
          ],
        ]),
        if (checkIn || b.status == 'CheckedIn')
          ChargeButton(checkIn ? 'Check In' : 'View Charging', () => widget.onCheckIn(checkIn ? b.bookingReference : '')),
      ]),
    );
  }
}
