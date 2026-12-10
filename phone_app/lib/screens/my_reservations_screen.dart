import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../services/reservation_service.dart';
import '../services/station_service.dart';
import 'reserve_slot_screen.dart';
import 'ui_helpers.dart';

/// Builds a reminder message when a booking is near start or check-in deadline [RSV-7].
String? buildReservationReminder(
  List<Reservation> bookings,
  DateTime now,
  int leadMinutes, {
  bool arabic = false,
}) {
  for (final b in bookings) {
    if (b.status != 'Confirmed') continue;
    final toStart = b.startTime.difference(now).inMinutes;
    final toDeadline = b.checkInDeadline.difference(now).inMinutes;
    final place = b.stationName ?? b.bookingReference;
    if (toStart <= 0 && toDeadline >= 0) {
      return arabic
          ? 'سجّل وصولك الآن في $place — متبقي ${toDeadline + 1} دقيقة قبل انتهاء فترة السماح.'
          : 'Check in now for $place — ${toDeadline + 1} min left before grace period ends.';
    }
    if (toStart > 0 && toStart <= leadMinutes) {
      return arabic
          ? 'حجزك القادم في $place يبدأ خلال $toStart دقيقة.'
          : 'Upcoming reservation at $place starts in $toStart min.';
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
      tr(context, 'Cancel reservation?', 'إلغاء الحجز؟'),
      body: tr(context, 'This will release the reserved time slot.', 'سيؤدي هذا إلى تحرير الوقت المحجوز.'),
      cancel: tr(context, 'Keep Booking', 'إبقاء الحجز'),
      confirm: tr(context, 'Cancel Booking', 'إلغاء الحجز'),
    );
    if (ok && mounted) await _perform(() => service.cancelReservation(b.reservationId));
  }

  Future<void> _modify(Reservation b) => _perform(() async {
    final station = (await StationService().getStations())
        .where((s) => s.chargers.any((c) => c.chargerId == b.chargerId))
        .firstOrNull;
    if (!mounted) return;
    if (station == null) {
      throw StateError(tr(context, 'The original station is no longer available.', 'المحطة الأصلية لم تعد متاحة.'));
    }
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => ReserveSlotScreen(station: station, existing: b)));
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
      child: Row(children: [
        Expanded(child: Text(tr(context, 'My Bookings', 'حجوزاتي'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900))),
        PopupMenuButton<int>(
          tooltip: tr(context, 'Reminder time', 'وقت التذكير'),
          icon: const Icon(Icons.notifications_active_outlined),
          onSelected: (m) => setState(() => reminderMinutes = m),
          itemBuilder: (ctx) => [
            for (final m in const [15, 30, 60])
              CheckedPopupMenuItem(
                value: m,
                checked: reminderMinutes == m,
                child: Text(tr(ctx, 'Remind $m min before', 'تذكير قبل $m دقيقة')),
              ),
          ],
        ),
        IconButton(tooltip: tr(context, 'Refresh bookings', 'تحديث الحجوزات'), onPressed: _refresh, icon: const Icon(Icons.refresh)),
      ]),
    ),
    Expanded(
      child: LoadView(
        future: bookings,
        onRetry: _refresh,
        builder: (items) {
          if (items.isEmpty) return Center(child: Text(tr(context, 'No upcoming bookings.', 'لا توجد حجوزات قادمة.')));
          final alert = buildReservationReminder(items, DateTime.now(), reminderMinutes, arabic: isArabic(context));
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
    final minsToStart = b.startTime.difference(now).inMinutes + 1;
    return Surface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.ev_station, color: orange),
          title: Text(b.stationName ?? tr(context, 'Charging Station', 'محطة شحن'), style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${b.portId ?? tr(context, 'Charger', 'الشاحن')} · ${localDate(context, b.startTime)}\n${localTime(context, b.startTime)} – ${localTime(context, b.endTime)}'),
          trailing: StatusBadge(b.status),
        ),
        Text(
          upcoming
              ? tr(context, 'Starts in $minsToStart min', 'يبدأ خلال $minsToStart دقيقة')
              : '${tr(context, 'Check-in deadline', 'آخر موعد لتسجيل الوصول')} · ${localTime(context, b.checkInDeadline)}',
        ),
        if (b.targetKWh != null || b.isPrepaid) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (b.targetKWh != null)
                Text(
                  tr(
                    context,
                    'Target: ${b.targetKWh!.toStringAsFixed(1)} kWh (Auto-disconnect)',
                    'الهدف: ${b.targetKWh!.toStringAsFixed(1)} ك.و.س (فصل تلقائي)',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: espresso),
                ),
              if (b.isPrepaid) const StatusBadge('Prepaid'),
            ],
          ),
        ],
        Wrap(spacing: 4, children: [
          TextButton.icon(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => SafeArea(child: Center(heightFactor: 1.1, child: BookingCode(reference: b.bookingReference))),
            ),
            icon: const Icon(Icons.qr_code_2),
            label: Text(tr(context, 'Show QR', 'عرض QR')),
          ),
          if (b.stationLatitude != null && b.stationLongitude != null)
            TextButton.icon(
              onPressed: () => openInGoogleMaps(
                context,
                latitude: b.stationLatitude!,
                longitude: b.stationLongitude!,
                label: b.stationName,
              ),
              icon: const Icon(Icons.directions_outlined),
              label: Text(tr(context, 'Google Maps', 'خرائط جوجل')),
            ),
          if (upcoming) ...[
            TextButton(onPressed: busy ? null : () => _modify(b), child: Text(tr(context, 'Modify', 'تعديل'))),
            TextButton(onPressed: busy ? null : () => _cancel(b), child: Text(tr(context, 'Cancel', 'إلغاء'))),
          ],
        ]),
        if (checkIn || b.status == 'CheckedIn')
          ChargeButton(
            checkIn ? tr(context, 'Check In', 'تسجيل الوصول') : tr(context, 'View Charging', 'عرض الشحن'),
            () => widget.onCheckIn(checkIn ? b.bookingReference : ''),
          ),
      ]),
    );
  }
}
