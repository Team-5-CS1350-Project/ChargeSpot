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
  late Future<(List<Vehicle>, List<PaymentMethod>)> loaded = _load();
  late final TextEditingController kwhController = TextEditingController(
    text: widget.existing?.targetKWh != null
        ? _formatKwhInput(widget.existing!.targetKWh!)
        : '50',
  );

  int? vehicleId, chargerId, paymentMethodId;
  int step = 0;
  DateTime? start;
  late Duration duration = widget.existing?.endTime.difference(widget.existing!.startTime) ?? const Duration(hours: 1);
  late bool chargeByEnergy = widget.existing?.targetKWh != null;
  late bool prepay = widget.existing?.isPrepaid ?? false;
  Reservation? result;
  bool busy = false;

  static String _formatKwhInput(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  Future<(List<Vehicle>, List<PaymentMethod>)> _load() =>
      (auth.getVehicles(), auth.getPaymentMethods()).wait;

  @override
  void initState() {
    super.initState();
    chargerId = widget.existing?.chargerId;
    start = widget.existing?.startTime.toLocal();
  }

  @override
  void dispose() {
    kwhController.dispose();
    super.dispose();
  }

  double? get _parsedKWh {
    final v = double.tryParse(kwhController.text.trim());
    return (v != null && v.isFinite && v > 0) ? v : null;
  }

  Duration _effectiveDuration(Charger? charger) {
    if (!chargeByEnergy) return duration;
    final kwh = _parsedKWh;
    if (kwh == null || charger == null) return const Duration(hours: 1);
    return estimateEnergyDuration(kwh, charger.currentType);
  }

  Future<void> _save(Vehicle vehicle, Charger charger, List<PaymentMethod> methods) async {
    final from = start!;
    if (!from.isAfter(DateTime.now())) {
      notifyUser(context, tr(context, 'Choose a future time slot.', 'اختر وقتًا مستقبليًا.'));
      setState(() => step = 1);
      return;
    }
    final targetKWh = chargeByEnergy ? _parsedKWh : null;
    if (chargeByEnergy && targetKWh == null) {
      notifyUser(context, tr(context, 'Enter a valid energy amount in kWh.', 'أدخل كمية طاقة صالحة بالكيلوواط/ساعة.'));
      setState(() => step = 1);
      return;
    }
    final orig = widget.existing;
    final doPrepay = orig == null && chargeByEnergy && prepay;
    if (doPrepay && methods.isEmpty) {
      notifyUser(context, tr(context, 'Add a saved payment card in Profile before prepaying.', 'أضف بطاقة دفع في حسابي قبل الدفع المسبق.'));
      setState(() => step = 1);
      return;
    }

    final effDuration = _effectiveDuration(charger);
    setState(() => busy = true);
    try {
      final booking = orig == null
          ? await service.reserveSlot(
              chargerId: charger.chargerId,
              vehicleId: vehicle.vehicleId,
              start: from,
              end: from.add(effDuration),
              targetKWh: targetKWh,
              prepay: doPrepay,
              paymentMethodId: doPrepay
                  ? (paymentMethodId ?? methods.firstOrNull?.paymentMethodId)
                  : null,
            )
          : await service.modifyReservation(
              reservationId: orig.reservationId,
              newChargerId: charger.chargerId,
              newStart: from,
              newEnd: from.add(effDuration),
              targetKWh: orig.isPrepaid ? orig.targetKWh : targetKWh,
            );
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
          stationLatitude: widget.station.latitude,
          stationLongitude: widget.station.longitude,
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
        future: loaded,
        onRetry: () => setState(() { loaded = _load(); }),
        builder: (tuple) {
          final (list, methods) = tuple;
          final orig = widget.existing;
          final eligible = orig?.vehicleId == null ? list : list.where((v) => v.vehicleId == orig!.vehicleId).toList();
          final vehicle = eligible.where((v) => v.vehicleId == vehicleId).firstOrNull ?? eligible.firstOrNull;
          if (vehicle == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(context, 'Add a compatible vehicle in Profile before reserving.', 'أضف مركبة متوافقة في حسابي قبل الحجز.'),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final chargers = widget.station.chargers
              .where((c) => c.connectorType == vehicle.connectorType && c.status != 'OutOfService' && !c.isFlagged)
              .toList();
          final charger = chargers.where((c) => c.chargerId == chargerId).firstOrNull;
          final now = DateTime.now();
          final nextHour = DateTime(now.year, now.month, now.day, now.hour + 1);
          final slots = List.generate(3, (i) => nextHour.add(Duration(hours: i)));
          final effDuration = _effectiveDuration(charger);
          final targetKWh = chargeByEnergy ? _parsedKWh : null;
          final estimatedCost = (targetKWh != null && charger != null)
              ? calculateSessionCost(targetKWh, charger.pricePerKWh)
              : null;
          final isCustomStart = start != null && !slots.contains(start);
          final selectedPm = methods.where((m) => m.paymentMethodId == paymentMethodId).firstOrNull ?? methods.firstOrNull;
          final stepLabels = [
            tr(context, 'Charger', 'الشاحن'),
            tr(context, 'Time & Plan', 'الوقت والخطة'),
            tr(context, 'Confirm', 'التأكيد'),
          ];
          final canProceedStep1 = start != null &&
              (!chargeByEnergy || targetKWh != null) &&
              (!(orig == null && chargeByEnergy && prepay) || methods.isNotEmpty);

          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 18), children: [
                Text(
                  orig == null ? tr(context, 'Reserve a Charger', 'احجز شاحنًا') : tr(context, 'Modify Reservation', 'تعديل الحجز'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  for (final (i, label) in stepLabels.indexed)
                    Expanded(
                      child: Column(children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: step >= i ? orange : const Color(0xffeadfd7),
                          foregroundColor: step >= i ? Colors.white : espresso,
                          child: step > i ? const Icon(Icons.check, size: 16) : Text('${i + 1}'),
                        ),
                        const SizedBox(height: 6),
                        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5)),
                      ]),
                    ),
                ]),
                const SizedBox(height: 22),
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
                    decoration: InputDecoration(labelText: tr(context, 'Vehicle', 'المركبة')),
                    items: eligible
                        .map((v) => DropdownMenuItem(
                              value: v.vehicleId,
                              child: Text('${v.displayName} · ${v.connectorType}'),
                            ))
                        .toList(),
                    onChanged: orig?.vehicleId != null ? null : (id) => setState(() { vehicleId = id; chargerId = null; }),
                  ),
                  const SizedBox(height: 14),
                  Text(tr(context, 'Choose a Charger', 'اختر الشاحن'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  if (chargers.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Text(tr(context, 'No compatible chargers at this station.', 'لا توجد شواحن متوافقة في هذه المحطة.')),
                    ),
                  for (final c in chargers)
                    _choice(
                      selected: c.chargerId == chargerId,
                      title: '${c.portId} · ${c.currentType} · ${c.connectorType}',
                      subtitle: '${money(c.pricePerKWh, context)}/${kwhUnit(context)}',
                      trailing: StatusBadge(c.status),
                      onTap: () => setState(() => chargerId = c.chargerId),
                    ),
                ],
                if (step == 1) ...[
                  Text(tr(context, 'Select Start Time', 'اختر وقت البدء'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  for (final s in slots)
                    _choice(
                      selected: s == start,
                      title: '${localDate(context, s)} · ${localTime(context, s)}',
                      subtitle: tr(
                        context,
                        'Ends around ${localTime(context, s.add(effDuration))}',
                        'ينتهي تقريبًا الساعة ${localTime(context, s.add(effDuration))}',
                      ),
                      onTap: () => setState(() => start = s),
                    ),
                  const SizedBox(height: 6),
                  // Prominent, unmistakable custom date & time picker card [Req #3]
                  Card(
                    elevation: 0,
                    color: isCustomStart ? const Color(0xffffe4cc) : const Color(0xfffff3e8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: orange, width: isCustomStart ? 2 : 1.3),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final picked = await pickStart(context, start);
                        if (picked != null && mounted) setState(() => start = picked);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        child: Row(children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: orange.withValues(alpha: .15),
                            child: const Icon(Icons.edit_calendar_outlined, color: orange),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                tr(context, 'Pick Another Date & Time', 'اختر تاريخًا ووقتًا آخر'),
                                style: const TextStyle(fontWeight: FontWeight.w800, color: espresso),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isCustomStart
                                    ? '${localDate(context, start!)} · ${localTime(context, start!)}'
                                    : tr(context, 'Choose any custom day and start time', 'حدد أي يوم ووقت بدء مناسب لك'),
                                style: TextStyle(fontSize: 12.5, color: isCustomStart ? orange : Colors.brown.shade700, fontWeight: isCustomStart ? FontWeight.w700 : FontWeight.normal),
                              ),
                            ]),
                          ),
                          Icon(trailingChevron(context), color: orange),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(tr(context, 'Charging Plan', 'خطة الشحن'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: false,
                          icon: const Icon(Icons.schedule_outlined),
                          label: Text(tr(context, 'By Duration', 'بالمدة')),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: const Icon(Icons.bolt),
                          label: Text(tr(context, 'By Energy (kWh)', 'بالطاقة (ك.و.س)')),
                        ),
                      ],
                      selected: {chargeByEnergy},
                      onSelectionChanged: orig?.isPrepaid == true
                          ? null
                          : (v) => setState(() {
                                chargeByEnergy = v.first;
                                if (!chargeByEnergy) prepay = false;
                              }),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!chargeByEnergy)
                    DropdownButtonFormField<Duration>(
                      initialValue: duration,
                      decoration: InputDecoration(labelText: tr(context, 'Duration', 'المدة')),
                      items: {duration, const Duration(minutes: 30), const Duration(hours: 1), const Duration(hours: 2)}
                          .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text(tr(context, '${d.inMinutes} minutes', '${d.inMinutes} دقيقة')),
                              ))
                          .toList(),
                      onChanged: (d) { if (d != null) setState(() => duration = d); },
                    )
                  else ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final preset in const [20, 50, 80])
                          ChoiceChip(
                            label: Text('$preset ${kwhUnit(context)}'),
                            selected: targetKWh == preset.toDouble(),
                            onSelected: orig?.isPrepaid == true
                                ? null
                                : (_) => setState(() => kwhController.text = '$preset'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: kwhController,
                      enabled: orig?.isPrepaid != true,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: tr(context, 'Energy Amount (kWh)', 'كمية الطاقة المطلوبة (ك.و.س)'),
                        hintText: '50',
                        prefixIcon: const Icon(Icons.bolt, color: orange),
                        suffixText: kwhUnit(context),
                        errorText: kwhController.text.trim().isNotEmpty && targetKWh == null
                            ? tr(context, 'Enter a positive number', 'أدخل رقمًا موجبًا')
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Surface(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          const Icon(Icons.power_off_outlined, color: orange, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              targetKWh != null
                                  ? tr(
                                      context,
                                      'Auto-disconnect at ${_formatKwhInput(targetKWh)} kWh (~${effDuration.inMinutes} min slot)',
                                      'فصل تلقائي للشاحن عند ${_formatKwhInput(targetKWh)} ك.و.س (حجز ~${effDuration.inMinutes} دقيقة)',
                                    )
                                  : tr(context, 'Charger disconnects automatically at your kWh limit.', 'سيتوقف الشاحن تلقائيًا عند الوصول لكمية الطاقة المحددة.'),
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                        ]),
                        if (estimatedCost != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${tr(context, 'Total for selected energy', 'إجمالي الطاقة المحددة')}: ${money(estimatedCost, context)}',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: espresso),
                          ),
                        ],
                      ]),
                    ),
                    if (orig == null) ...[
                      const SizedBox(height: 8),
                      Surface(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Column(children: [
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: const Icon(Icons.credit_score_outlined, color: orange),
                            title: Text(tr(context, 'Prepay Now', 'الدفع المسبق الآن'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(
                              estimatedCost != null
                                  ? tr(
                                      context,
                                      'Pay ${money(estimatedCost, context)} upfront & auto-disconnect at target.',
                                      'ادفع ${money(estimatedCost, context)} مسبقًا مع فصل تلقائي عند اكتمال الكمية.',
                                    )
                                  : tr(context, 'Pay upfront for the selected kWh.', 'ادفع مسبقًا مقابل كمية الطاقة المحددة.'),
                            ),
                            value: prepay,
                            onChanged: (v) => setState(() => prepay = v),
                          ),
                          if (prepay) ...[
                            if (methods.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  tr(context, 'No saved payment cards found. Add a card in Profile to prepay.', 'لا توجد بطاقات دفع محفوظة. أضف بطاقة في حسابي للدفع المسبق.'),
                                  style: TextStyle(color: Colors.red.shade700, fontSize: 12.5),
                                ),
                              )
                            else
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: DropdownButtonFormField<int>(
                                  initialValue: selectedPm?.paymentMethodId,
                                  decoration: InputDecoration(labelText: tr(context, 'Payment Method', 'وسيلة الدفع')),
                                  items: methods
                                      .map((m) => DropdownMenuItem(
                                            value: m.paymentMethodId,
                                            child: Text('${m.label} •••• ${m.last4}'),
                                          ))
                                      .toList(),
                                  onChanged: (id) => setState(() => paymentMethodId = id),
                                ),
                              ),
                          ],
                        ]),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                  Text(tr(context, 'The selected time is checked when you confirm.', 'سيتم التحقق من توفر الوقت المحدد عند التأكيد.')),
                ],
                if (step == 2 && charger != null && start != null)
                  Surface(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(tr(context, 'Reservation Summary', 'ملخص الحجز'), style: const TextStyle(fontWeight: FontWeight.w900)),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.directions_car_outlined),
                        title: Text(tr(context, 'Vehicle', 'المركبة')),
                        trailing: Text(vehicle.displayName),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.ev_station_outlined),
                        title: Text(tr(context, 'Charger', 'الشاحن')),
                        trailing: Text(charger.portId),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: Text(localDate(context, start!)),
                        subtitle: Text('${localTime(context, start!)} – ${localTime(context, start!.add(effDuration))}'),
                      ),
                      if (chargeByEnergy && targetKWh != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.bolt, color: orange),
                          title: Text(tr(context, 'Energy Target (Auto-Disconnect)', 'هدف الطاقة (فصل تلقائي)')),
                          trailing: Text('${_formatKwhInput(targetKWh)} ${kwhUnit(context)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.payments_outlined),
                        title: Text(tr(context, 'Quoted Rate', 'السعر المعتمد')),
                        trailing: Text('${money(charger.pricePerKWh, context)}/${kwhUnit(context)}'),
                      ),
                      if (orig == null && chargeByEnergy && prepay && estimatedCost != null)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.credit_score_outlined, color: Colors.green),
                          title: Text(tr(context, 'Prepaid Total', 'إجمالي الدفع المسبق')),
                          subtitle: selectedPm != null ? Text('${selectedPm.label} •••• ${selectedPm.last4}') : null,
                          trailing: Text(money(estimatedCost, context), style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                      const Divider(),
                      Text(
                        chargeByEnergy && prepay && orig == null
                            ? tr(
                                context,
                                'Check in within 15 minutes of the start time. Your session is prepaid and the charger will disconnect automatically once the target energy is delivered.',
                                'قم بتسجيل الوصول خلال 15 دقيقة من وقت البدء. جلستك مدفوعة مسبقًا وسيفصل الشاحن تلقائيًا فور تسليم كمية الطاقة المحددة.',
                              )
                            : tr(
                                context,
                                'Check in within 15 minutes of the start time. Final cost is based on energy used.',
                                'قم بتسجيل الوصول خلال 15 دقيقة من وقت البدء. يتم احتساب التكلفة النهائية بناءً على الطاقة المستهلكة.',
                              ),
                      ),
                    ]),
                  ),
              ]),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ChargeButton(
                  busy
                      ? tr(context, 'Confirming…', 'جارٍ التأكيد…')
                      : (step == 2
                          ? (orig == null && chargeByEnergy && prepay && estimatedCost != null
                              ? tr(context, 'Prepay & Confirm (${money(estimatedCost, context)})', 'الدفع المسبق والتأكيد (${money(estimatedCost, context)})')
                              : tr(context, 'Confirm Reservation', 'تأكيد الحجز'))
                          : tr(context, 'Next', 'التالي')),
                  (step == 0 && charger == null) || (step == 1 && !canProceedStep1) || busy
                      ? null
                      : () => step == 2 ? _save(vehicle, charger!, methods) : setState(() => step++),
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
  const ConfirmationScreen({
    super.key,
    required this.booking,
    required this.onDone,
    this.stationName,
    this.portId,
    this.stationLatitude,
    this.stationLongitude,
  });
  final Reservation booking;
  final VoidCallback onDone;
  final String? stationName, portId;
  final double? stationLatitude, stationLongitude;

  Future<void> _addToCalendar(BuildContext context) async {
    String fmt(DateTime d) => '${d.toUtc().toIso8601String().split('.').first.replaceAll(RegExp(r'[-:]'), '')}Z';
    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': tr(context, 'ChargeSpot reservation', 'حجز ChargeSpot'),
      'dates': '${fmt(booking.startTime)}/${fmt(booking.endTime)}',
      'location': booking.stationName ?? stationName ?? '',
      'details': tr(context, 'Charge your vehicle at ChargeSpot.', 'اشحن مركبتك في ChargeSpot.'),
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && context.mounted) {
        notifyUser(context, tr(context, 'Could not open Google Calendar.', 'تعذر فتح تقويم جوجل.'));
      }
    } catch (e) {
      if (context.mounted) notifyUser(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lat = booking.stationLatitude ?? stationLatitude;
    final lng = booking.stationLongitude ?? stationLongitude;
    final stName = booking.stationName ?? stationName ?? tr(context, 'Reserved station', 'المحطة المحجوزة');
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffd94705), orange, Color(0xffffe1cb)]),
        ),
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(onPressed: onDone, icon: const Icon(Icons.close, color: Colors.white)),
            ),
            const SizedBox(height: 18),
            const CircleAvatar(radius: 46, backgroundColor: Color(0x35ffffff), child: Icon(Icons.check_rounded, size: 58, color: Colors.white)),
            const SizedBox(height: 18),
            Text(
              tr(context, 'Reservation Confirmed!', 'تم تأكيد الحجز!'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              tr(context, 'Your charger has been reserved successfully.', 'تم حجز الشاحن الخاص بك بنجاح.'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 22),
            Surface(
              child: Column(children: [
                BookingCode(reference: booking.bookingReference),
                const SizedBox(height: 12),
                Text(stName, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${booking.portId ?? portId ?? tr(context, 'Charger', 'الشاحن')} · ${localDate(context, booking.startTime)}'),
                Text('${localTime(context, booking.startTime)} – ${localTime(context, booking.endTime)}'),
                Text('${tr(context, 'Check in by', 'آخر موعد لتسجيل الوصول')} ${localTime(context, booking.checkInDeadline)}'),
                if (booking.targetKWh != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      context,
                      'Target: ${booking.targetKWh!.toStringAsFixed(1)} kWh (Auto-disconnect)',
                      'الهدف: ${booking.targetKWh!.toStringAsFixed(1)} ك.و.س (فصل تلقائي)',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: espresso),
                  ),
                ],
                if (booking.isPrepaid) ...[
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const StatusBadge('Prepaid'),
                      Text(money(booking.prepaidAmount, context), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            if (lat != null && lng != null) ...[
              FilledButton.tonalIcon(
                onPressed: () => openInGoogleMaps(context, latitude: lat, longitude: lng, label: stName),
                icon: const Icon(Icons.map_outlined),
                label: Text(tr(context, 'Open in Google Maps', 'فتح الموقع في خرائط جوجل')),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton.tonalIcon(
              onPressed: () => _addToCalendar(context),
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text(tr(context, 'Add to Calendar', 'إضافة إلى التقويم')),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: onDone,
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text(tr(context, 'View My Bookings', 'عرض حجوزاتي')),
            ),
          ]),
        ),
      ),
    );
  }
}

class BookingCode extends StatelessWidget {
  const BookingCode({super.key, required this.reference});
  final String reference;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Semantics(
      label: tr(context, 'Booking QR code', 'رمز QR للحجز'),
      child: QrImageView(data: reference, size: 120, backgroundColor: Colors.white),
    ),
    TextButton.icon(
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: reference));
        if (context.mounted) notifyUser(context, tr(context, 'Booking reference copied.', 'تم نسخ رمز الحجز.'));
      },
      icon: const Icon(Icons.copy_outlined, size: 17),
      label: Text(reference),
    ),
  ]);
}
