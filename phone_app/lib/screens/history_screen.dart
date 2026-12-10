import 'package:material_ui/material_ui.dart';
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
  late Future<(List<ChargingSession>, List<Reservation>)> data = _load();

  Future<(List<ChargingSession>, List<Reservation>)> _load() =>
      (auth.getChargingHistory(), auth.getReservationHistory()).wait;

  Future<void> _showReceipt(ChargingSession s) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => _HistoryReceipt(initial: charging.getReceiptForSession(s.sessionId), session: s, retry: () => charging.getReceiptForSession(s.sessionId)),
  );

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(tr(context, 'History', 'السجل')),
        bottom: TabBar(tabs: [Tab(text: tr(context, 'Charging', 'الشحن')), Tab(text: tr(context, 'Bookings', 'الحجوزات'))]),
      ),
      body: LoadView(
        future: data,
        onRetry: () => setState(() { data = _load(); }),
        builder: (items) {
          final (sessions, bookings) = items;
          return TabBarView(children: [
            _list([
              for (final s in sessions.where((s) => !s.isActive))
                Surface(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bolt, color: orange),
                    title: Text(s.stationName ?? tr(context, 'Charging Station', 'محطة شحن')),
                    subtitle: Text('${localDate(context, s.startedAt)} · ${s.energyKWh.toStringAsFixed(1)} ${kwhUnit(context)}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(money(s.totalCost, context), style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (s.paymentStatus != null) ...[
                          const SizedBox(height: 2),
                          StatusBadge(s.paymentStatus!),
                        ],
                      ],
                    ),
                    onTap: () => _showReceipt(s),
                  ),
                ),
            ], tr(context, 'No completed charging sessions.', 'لا توجد جلسات شحن مكتملة.')),
            _list([
              for (final b in bookings.where((b) => b.status != 'Confirmed' && b.status != 'CheckedIn'))
                Surface(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_available, color: orange),
                    title: Text(b.stationName ?? tr(context, 'Charging Station', 'محطة شحن')),
                    subtitle: Text('${localDate(context, b.startTime)} · ${b.bookingReference}'),
                    trailing: StatusBadge(b.status),
                  ),
                ),
            ], tr(context, 'No past reservations.', 'لا توجد حجوزات سابقة.')),
          ]);
        },
      ),
    ),
  );

  Widget _list(List<Widget> items, String empty) => items.isEmpty
      ? Center(child: Text(empty))
      : ListView.separated(padding: const EdgeInsets.all(16), itemCount: items.length, separatorBuilder: (_, _) => const SizedBox(height: 10), itemBuilder: (_, i) => items[i]);
}

class _HistoryReceipt extends StatefulWidget {
  const _HistoryReceipt({required this.initial, required this.session, required this.retry});
  final Future<PaymentReceipt?> initial;
  final ChargingSession session;
  final Future<PaymentReceipt?> Function() retry;
  @override
  State<_HistoryReceipt> createState() => _HistoryReceiptState();
}

class _HistoryReceiptState extends State<_HistoryReceipt> {
  late Future<PaymentReceipt?> data = widget.initial;
  bool retrying = false;

  Future<void> _retryPayment() async {
    setState(() => retrying = true);
    try {
      await ChargingBillingService().endAndPaySession(widget.session.sessionId);
      if (mounted) setState(() { data = widget.retry(); });
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => retrying = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: LoadView(
        future: data,
        onRetry: () => setState(() { data = widget.retry(); }),
        builder: (r) => r == null
            ? Text(tr(context, 'A receipt is not available for this session.', 'الإيصال غير متاح لهذه الجلسة.'))
            : SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ReceiptDetails(receipt: r, stationFallback: widget.session.stationName, duration: widget.session.endedAt?.difference(widget.session.startedAt)),
                  if (r.status == 'Failed') ...[
                    const SizedBox(height: 12),
                    ChargeButton(
                      retrying ? tr(context, 'Retrying…', 'جارٍ إعادة المحاولة…') : tr(context, 'Retry Payment', 'إعادة الدفع'),
                      retrying ? null : _retryPayment,
                    ),
                  ],
                ]),
              ),
      ),
    ),
  );
}
