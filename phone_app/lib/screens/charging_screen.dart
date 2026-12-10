import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../data/models.dart';
import '../data/supabase_client.dart';
import '../services/auth_profile_service.dart';
import '../services/charging_billing_service.dart';
import 'ui_helpers.dart';

class ChargingScreen extends StatefulWidget {
  const ChargingScreen({super.key, this.reference});
  final String? reference;
  @override
  State<ChargingScreen> createState() => _ChargingScreenState();
}

class _ChargingScreenState extends State<ChargingScreen> {
  final service = ChargingBillingService();
  late final reference = TextEditingController(text: widget.reference);
  Timer? clock, readings;
  StreamSubscription<ChargingSession?>? sessionSub;
  ChargingSession? session;
  PaymentReceipt? receipt;
  Object? error;
  bool loading = true, busy = false, refreshing = false;

  @override
  void initState() {
    super.initState();
    _load();
    clock = Timer.periodic(const Duration(seconds: 1), (_) { if (session?.isActive == true) setState(() {}); });
    readings = Timer.periodic(AppConfig.liveSessionRefreshInterval, (_) => _refreshSession());
  }

  @override
  void didUpdateWidget(covariant ChargingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reference != null && widget.reference != oldWidget.reference) reference.text = widget.reference!;
  }

  @override
  void dispose() {
    clock?.cancel();
    readings?.cancel();
    sessionSub?.cancel();
    reference.dispose();
    super.dispose();
  }

  void _watchActive(ChargingSession s) {
    sessionSub?.cancel();
    if (s.isActive) {
      sessionSub = service.watchSession(s.sessionId).listen(
        (_) => _refreshSession(),
        onError: (_) {},
      );
    }
  }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final active = await service.getActiveSession();
      if (!mounted) return;
      if (active != null) {
        setState(() => session = active);
        _watchActive(active);
      } else {
        final failed = await service.getLatestFailedPayment();
        if (mounted && failed != null) setState(() { session = failed.$1; receipt = failed.$2; });
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _refreshSession() async {
    final cur = session;
    if (cur == null || refreshing || busy || (!cur.isActive && receipt != null)) return;
    refreshing = true;
    try {
      final upd = await service.getSession(cur.sessionId);
      if (!mounted || session?.sessionId != upd.sessionId) return;
      setState(() => session = upd);
      if (!upd.isActive && receipt == null) {
        final pay = await service.getReceiptForSession(upd.sessionId);
        if (mounted && session?.sessionId == upd.sessionId && receipt == null) setState(() => receipt = pay);
      }
    } catch (e) {
      if (mounted && session?.sessionId == cur.sessionId) notifyUser(context, e);
    } finally {
      refreshing = false;
    }
  }

  Future<void> _run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pay({int? methodId}) => _run(() async {
    final sid = session!.sessionId;
    final res = await service.endAndPaySession(sid, paymentMethodId: methodId);
    final upd = await service.getSession(sid);
    if (mounted) {
      sessionSub?.cancel();
      setState(() { session = upd; receipt = res; });
    }
  });

  Future<void> _choosePayment({bool isRetry = false}) async {
    List<PaymentMethod> methods;
    try {
      methods = await AuthProfileService().getPaymentMethods();
    } catch (e) {
      if (mounted) notifyUser(context, e);
      return;
    }
    if (!mounted) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(isRetry ? tr(context, 'Choose Payment Method', 'اختر وسيلة الدفع') : tr(context, 'Stop and Pay', 'إيقاف الشحن والدفع')),
        children: [
          for (final m in methods) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, m.paymentMethodId), child: Text('${m.label} •••• ${m.last4}')),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 0), child: Text(tr(context, 'Use default simulated payment', 'استخدام وسيلة الدفع الافتراضية'))),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx), child: Text(isRetry ? tr(context, 'Cancel', 'إلغاء') : tr(context, 'Keep Charging', 'متابعة الشحن'))),
        ],
      ),
    );
    if (picked != null && mounted) await _pay(methodId: picked == 0 ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error.toString()), TextButton(onPressed: _load, child: const Text('Retry'))]));
    }
    if (receipt != null) {
      final p = receipt!;
      return ListView(padding: const EdgeInsets.all(20), children: [
        ReceiptDetails(receipt: p, stationFallback: session?.stationName, duration: p.duration ?? session?.endedAt?.difference(session!.startedAt)),
        const SizedBox(height: 16),
        if (p.status == 'Failed') ...[
          ChargeButton(busy ? tr(context, 'Retrying…', 'جارٍ إعادة المحاولة…') : tr(context, 'Retry Payment', 'إعادة الدفع'), busy ? null : () => _pay()),
          const SizedBox(height: 8),
          OutlinedButton.icon(onPressed: busy ? null : () => _choosePayment(isRetry: true), icon: const Icon(Icons.credit_card_outlined), label: Text(tr(context, 'Change Card & Retry', 'تغيير البطاقة وإعادة المحاولة'))),
        ] else
          ChargeButton(tr(context, 'Done', 'تم'), () => setState(() { session = null; receipt = null; reference.clear(); })),
      ]);
    }
    if (session == null) {
      return ListView(padding: const EdgeInsets.all(20), children: [
        Text(tr(context, 'Start Charging', 'بدء الشحن'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Surface(
          child: Column(children: [
            const Icon(Icons.qr_code_2_rounded, size: 68, color: orange),
            const Text('Enter the reference from your booking.'),
            const SizedBox(height: 16),
            TextField(
              controller: reference,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: 'Booking Reference',
                prefixIcon: const Icon(Icons.confirmation_number_outlined),
                suffixIcon: IconButton(
                  tooltip: 'Scan booking QR',
                  onPressed: busy ? null : () async {
                    final code = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const _BookingScanner()));
                    if (mounted && code != null) reference.text = code;
                  },
                  icon: const Icon(Icons.qr_code_scanner),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ChargeButton(
              busy ? 'Checking In…' : 'Check In',
              busy ? null : () => _run(() async {
                if (reference.text.trim().isEmpty) return notifyUser(context, 'Enter your booking reference.');
                final started = await service.checkIn(reference.text.trim().toUpperCase());
                final full = await service.getSession(started.sessionId);
                if (mounted) { setState(() => session = full); _watchActive(full); }
              }),
              icon: Icons.electric_bolt,
            ),
          ]),
        ),
      ]);
    }

    final active = session!;
    final elapsed = (active.endedAt ?? DateTime.now()).difference(active.startedAt);
    final estimate = active.isActive ? active.energyKWh * active.rateApplied : active.totalCost;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: warmGradient),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        const SizedBox(height: 12),
        Text(active.isActive ? 'Charging in Progress' : 'Charging Complete', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
        const SizedBox(height: 28),
        Center(
          child: Container(
            width: 186,
            height: 186,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x307a270a),
              border: Border.all(width: 9, color: const Color(0xffffab65)),
              boxShadow: const [BoxShadow(color: Color(0x80ff871e), blurRadius: 28)],
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.bolt, size: 36, color: Colors.white),
              Text(active.energyKWh.toStringAsFixed(1), style: const TextStyle(color: Colors.white, fontSize: 45, fontWeight: FontWeight.w900)),
              const Text('kWh delivered', style: TextStyle(color: Colors.white)),
            ]),
          ),
        ),
        const SizedBox(height: 26),
        Row(children: [
          _metric(Icons.bolt, '${active.energyKWh.toStringAsFixed(1)} kWh', 'Energy'),
          _metric(Icons.access_time, durationLabel(elapsed), 'Duration'),
          _metric(Icons.payments_outlined, money(estimate), 'Cost'),
        ]),
        const SizedBox(height: 24),
        FilledButton.tonalIcon(
          onPressed: busy ? null : (active.isActive ? _choosePayment : () => _pay()),
          icon: Icon(active.isActive ? Icons.stop_rounded : Icons.receipt_long_outlined),
          label: Text(busy ? 'Processing…' : (active.isActive ? 'Stop Charging' : 'Complete Payment')),
        ),
      ]),
    );
  }

  Widget _metric(IconData icon, String value, String label) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      decoration: BoxDecoration(color: const Color(0x24ffffff), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Icon(icon, color: Colors.white),
        const SizedBox(height: 6),
        FittedBox(child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white))),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white)),
      ]),
    ),
  );
}

String durationLabel(Duration value) {
  final s = value.inSeconds.clamp(0, 1 << 30);
  String p(int v) => v.toString().padLeft(2, '0');
  return '${p(s ~/ 3600)}:${p(s ~/ 60 % 60)}:${p(s % 60)}';
}

class ReceiptDetails extends StatelessWidget {
  const ReceiptDetails({super.key, required this.receipt, this.duration, this.stationFallback});
  final PaymentReceipt receipt;
  final Duration? duration;
  final String? stationFallback;

  @override
  Widget build(BuildContext context) {
    final station = receipt.stationName ?? stationFallback;
    final dur = duration ?? receipt.duration;
    return Surface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.receipt_long_outlined, color: orange, size: 46),
        Text('Digital Receipt', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        Center(child: StatusBadge(receipt.status)),
        if (station != null) Text('Station · $station'),
        Text('Reference · ${receipt.paymentReference}'),
        if (dur != null) Text('Duration · ${durationLabel(dur)}'),
        Text('${receipt.energyKWh.toStringAsFixed(2)} kWh · ${money(receipt.rateApplied)}/kWh'),
        if (receipt.failureReason != null) Text(receipt.failureReason!),
        const Divider(),
        Text(money(receipt.totalCost), textAlign: TextAlign.end, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

class _BookingScanner extends StatefulWidget {
  const _BookingScanner();
  @override
  State<_BookingScanner> createState() => _BookingScannerState();
}

class _BookingScannerState extends State<_BookingScanner> {
  bool handled = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan Booking QR')),
    body: MobileScanner(
      errorBuilder: (_, _) => const Center(child: Padding(padding: EdgeInsets.all(20), child: Text('Camera unavailable. Go back and enter the booking reference.'))),
      onDetect: (cap) {
        if (handled) return;
        for (final b in cap.barcodes) {
          final v = b.rawValue?.trim().toUpperCase();
          if (v != null && v.startsWith('CS-')) { handled = true; Navigator.pop(context, v); break; }
        }
      },
    ),
  );
}
