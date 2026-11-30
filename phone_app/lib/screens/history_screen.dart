import 'package:flutter/material.dart';
import '../data/models.dart';
import '../services/auth_profile_service.dart';
import '../services/charging_billing_service.dart';
import 'charging_screen.dart';
import 'ui_helpers.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final auth = AuthProfileService();
  final charging = ChargingBillingService();
  late Future<(List<ChargingSession>, List<Reservation>)> data = load();

  Future<(List<ChargingSession>, List<Reservation>)> load() =>
      (auth.getChargingHistory(), auth.getReservationHistory()).wait;

  void refresh() => setState(() => data = load());

  Future<void> showReceipt(ChargingSession session) async {
    final future = charging.getReceiptForSession(session.sessionId);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => _HistoryReceipt(
        initial: future,
        session: session,
        retry: () => charging.getReceiptForSession(session.sessionId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Charging'),
            Tab(text: 'Bookings'),
          ],
        ),
      ),
      body: LoadView(
        future: data,
        onRetry: refresh,
        builder: (items) {
          final (sessions, bookings) = items;
          return TabBarView(
            children: [
              rows(
                sessions
                    .where((session) => !session.isActive)
                    .map(
                      (session) => Surface(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.bolt, color: orange),
                          title: Text(
                            session.stationName ?? 'Charging Station',
                          ),
                          subtitle: Text(
                            '${localDate(context, session.startedAt)} · ${session.energyKWh.toStringAsFixed(1)} kWh',
                          ),
                          trailing: Text(money(session.totalCost)),
                          onTap: () => showReceipt(session),
                        ),
                      ),
                    )
                    .toList(),
                'No completed charging sessions.',
              ),
              rows(
                bookings
                    .where(
                      (booking) =>
                          booking.status != 'Confirmed' &&
                          booking.status != 'CheckedIn',
                    )
                    .map(
                      (booking) => Surface(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.event_available,
                            color: orange,
                          ),
                          title: Text(
                            booking.stationName ?? 'Charging Station',
                          ),
                          subtitle: Text(
                            '${localDate(context, booking.startTime)} · ${booking.bookingReference}',
                          ),
                          trailing: StatusBadge(booking.status),
                        ),
                      ),
                    )
                    .toList(),
                'No past reservations.',
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget rows(List<Widget> items, String empty) => items.isEmpty
      ? Center(child: Text(empty))
      : ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, index) => items[index],
        );
}

class _HistoryReceipt extends StatefulWidget {
  const _HistoryReceipt({
    required this.initial,
    required this.session,
    required this.retry,
  });
  final Future<PaymentReceipt?> initial;
  final ChargingSession session;
  final Future<PaymentReceipt?> Function() retry;
  @override
  State<_HistoryReceipt> createState() => _HistoryReceiptState();
}

class _HistoryReceiptState extends State<_HistoryReceipt> {
  late Future<PaymentReceipt?> data = widget.initial;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: LoadView(
        future: data,
        onRetry: () => setState(() => data = widget.retry()),
        builder: (receipt) => receipt == null
            ? const Text('A receipt is not available for this session.')
            : SingleChildScrollView(
                child: ReceiptDetails(
                  receipt: receipt,
                  duration: widget.session.endedAt?.difference(
                    widget.session.startedAt,
                  ),
                ),
              ),
      ),
    ),
  );
}
