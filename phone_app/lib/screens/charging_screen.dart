import 'dart:async';
import 'package:flutter/material.dart';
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
  late final TextEditingController reference = TextEditingController(
    text: widget.reference,
  );
  Timer? clock;
  Timer? readings;
  ChargingSession? session;
  PaymentReceipt? receipt;
  Object? error;
  bool loading = true;
  bool busy = false;
  bool refreshing = false;

  @override
  void initState() {
    super.initState();
    load();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (session?.isActive == true) setState(() {});
    });
    readings = Timer.periodic(
      AppConfig.liveSessionRefreshInterval,
      (_) => refreshSession(),
    );
  }

  @override
  void didUpdateWidget(covariant ChargingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.reference;
    if (next != null && next != oldWidget.reference) reference.text = next;
  }

  Future<void> scan() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _BookingScanner()),
    );
    if (mounted && code != null) reference.text = code;
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final active = await service.getActiveSession();
      if (mounted && active != null) setState(() => session = active);
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> refreshSession() async {
    final current = session;
    if (current == null ||
        refreshing ||
        busy ||
        (!current.isActive && receipt != null)) {
      return;
    }
    refreshing = true;
    try {
      final update = await service.getSession(current.sessionId);
      if (!mounted || session?.sessionId != update.sessionId) return;
      setState(() => session = update);
      if (!update.isActive && receipt == null) {
        final payment = await service.getReceiptForSession(update.sessionId);
        if (mounted &&
            session?.sessionId == update.sessionId &&
            receipt == null) {
          setState(() => receipt = payment);
        }
      }
    } catch (failure) {
      if (mounted && session?.sessionId == current.sessionId) {
        notifyUser(context, failure);
      }
    } finally {
      refreshing = false;
    }
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
    } catch (failure) {
      if (mounted) notifyUser(context, failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pay({int? methodId}) => run(() async {
    final result = await service.endAndPaySession(
      session!.sessionId,
      paymentMethodId: methodId,
    );
    if (mounted) setState(() => receipt = result);
  });

  Future<void> choosePayment() async {
    List<PaymentMethod> methods;
    try {
      methods = await AuthProfileService().getPaymentMethods();
    } catch (failure) {
      if (mounted) notifyUser(context, failure);
      return;
    }
    if (!mounted) return;
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Stop and Pay'),
        children: [
          for (final method in methods)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, method.paymentMethodId),
              child: Text('${method.label} •••• ${method.last4}'),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 0),
            child: const Text('Use default simulated payment'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep Charging'),
          ),
        ],
      ),
    );
    if (selected != null && mounted) {
      await pay(methodId: selected == 0 ? null : selected);
    }
  }

  @override
  void dispose() {
    clock?.cancel();
    readings?.cancel();
    reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = session;
    final payment = receipt;
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error.toString()),
            TextButton(onPressed: load, child: const Text('Retry')),
          ],
        ),
      );
    }
    if (payment != null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ReceiptDetails(
            receipt: payment,
            duration: active?.endedAt?.difference(active.startedAt),
          ),
          const SizedBox(height: 16),
          if (payment.status == 'Failed')
            ChargeButton(
              busy ? 'Retrying…' : 'Retry Payment',
              busy ? null : () => pay(),
            ),
          if (payment.status != 'Failed')
            ChargeButton('Done', () {
              setState(() {
                session = null;
                receipt = null;
                reference.clear();
              });
            }),
        ],
      );
    }
    if (active == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Start Charging',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          Surface(
            child: Column(
              children: [
                const Icon(Icons.qr_code_2_rounded, size: 68, color: orange),
                const Text('Enter the reference from your booking.'),
                const SizedBox(height: 16),
                TextField(
                  controller: reference,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Booking Reference',
                    suffixIcon: IconButton(
                      tooltip: 'Scan booking QR',
                      onPressed: busy ? null : scan,
                      icon: const Icon(Icons.qr_code_scanner),
                    ),
                    prefixIcon: const Icon(Icons.confirmation_number_outlined),
                  ),
                ),
                const SizedBox(height: 16),
                ChargeButton(
                  busy ? 'Checking In…' : 'Check In',
                  busy
                      ? null
                      : () => run(() async {
                          if (reference.text.trim().isEmpty) {
                            notifyUser(
                              context,
                              'Enter your booking reference.',
                            );
                            return;
                          }
                          final started = await service.checkIn(
                            reference.text.trim().toUpperCase(),
                          );
                          if (mounted) setState(() => session = started);
                        }),
                  icon: Icons.electric_bolt,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final elapsed = (active.endedAt ?? DateTime.now()).difference(
      active.startedAt,
    );
    final estimate = active.isActive
        ? active.energyKWh * active.rateApplied
        : active.totalCost;
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: warmGradient),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 12),
          Text(
            active.isActive ? 'Charging in Progress' : 'Charging Complete',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w900,
            ),
          ),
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
                boxShadow: const [
                  BoxShadow(color: Color(0x80ff871e), blurRadius: 28),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.bolt, size: 36, color: Colors.white),
                  Text(
                    active.energyKWh.toStringAsFixed(1),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 45,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Text(
                    'kWh delivered',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              metric(
                Icons.bolt,
                '${active.energyKWh.toStringAsFixed(1)} kWh',
                'Energy',
              ),
              metric(Icons.access_time, durationLabel(elapsed), 'Duration'),
              metric(Icons.payments_outlined, money(estimate), 'Cost'),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton.tonalIcon(
            onPressed: busy
                ? null
                : active.isActive
                ? choosePayment
                : () => pay(),
            icon: Icon(
              active.isActive
                  ? Icons.stop_rounded
                  : Icons.receipt_long_outlined,
            ),
            label: Text(
              busy
                  ? 'Processing…'
                  : active.isActive
                  ? 'Stop Charging'
                  : 'Complete Payment',
            ),
          ),
        ],
      ),
    );
  }

  Widget metric(IconData icon, String value, String label) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      decoration: BoxDecoration(
        color: const Color(0x24ffffff),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(height: 6),
          FittedBox(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.white),
          ),
        ],
      ),
    ),
  );
}

String durationLabel(Duration value) {
  final seconds = value.inSeconds.clamp(0, 1 << 30);
  String pair(int value) => value.toString().padLeft(2, '0');
  return '${pair(seconds ~/ 3600)}:${pair(seconds ~/ 60 % 60)}:${pair(seconds % 60)}';
}

class ReceiptDetails extends StatelessWidget {
  const ReceiptDetails({super.key, required this.receipt, this.duration});
  final PaymentReceipt receipt;
  final Duration? duration;
  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.receipt_long_outlined, color: orange, size: 46),
        Text(
          'Digital Receipt',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        ),
        Center(child: StatusBadge(receipt.status)),
        if (receipt.stationName != null) Text(receipt.stationName!),
        Text(receipt.paymentReference),
        if (duration != null) Text('Duration · ${durationLabel(duration!)}'),
        Text(
          '${receipt.energyKWh.toStringAsFixed(2)} kWh · ${money(receipt.rateApplied)}/kWh',
        ),
        if (receipt.failureReason != null) Text(receipt.failureReason!),
        const Divider(),
        Text(
          money(receipt.totalCost),
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
      ],
    ),
  );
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
      errorBuilder: (context, error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Camera unavailable. Go back and enter the booking reference.',
          ),
        ),
      ),
      onDetect: (capture) {
        if (handled) return;
        for (final barcode in capture.barcodes) {
          final value = barcode.rawValue?.trim().toUpperCase();
          if (value != null && value.startsWith('CS-')) {
            handled = true;
            Navigator.pop(context, value);
            break;
          }
        }
      },
    ),
  );
}
