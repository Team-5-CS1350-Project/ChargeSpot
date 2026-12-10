import 'package:material_ui/material_ui.dart';
import '../data/models.dart';
import '../services/auth_profile_service.dart';
import 'history_screen.dart';
import 'ui_helpers.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.profile});
  final UserProfile profile;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final service = AuthProfileService();
  late Future<(List<Vehicle>, List<PaymentMethod>)> data = _load();
  bool busy = false;

  Future<(List<Vehicle>, List<PaymentMethod>)> _load() =>
      (service.getVehicles(), service.getPaymentMethods()).wait;
  void _refresh() => setState(() { data = _load(); });

  Future<void> _run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
      if (mounted) _refresh();
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _vehicleDialog({Vehicle? v, bool first = false}) async {
    final form = GlobalKey<FormState>();
    final carName = TextEditingController(text: v?.label.isNotEmpty == true ? v!.label : '');
    final plate = TextEditingController(text: v?.plateNumber);
    final make = TextEditingController(text: v?.make);
    final model = TextEditingController(text: v?.model);
    final year = TextEditingController(text: v?.year?.toString());
    final color = TextEditingController(text: v?.color);
    final cap = TextEditingController(text: v?.batteryCapacity.toString());
    var connector = v?.connectorType ?? kConnectors.first;
    var isDefault = v?.isDefault ?? first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(v == null ? tr(ctx, 'Add Vehicle', 'إضافة مركبة') : tr(ctx, 'Edit Vehicle', 'تعديل المركبة')),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: carName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: tr(ctx, 'Car Name / Label *', 'اسم / تسمية السيارة *'),
                  hintText: tr(ctx, 'e.g. Daily Tesla, Family SUV', 'مثال: سيارتي اليومية، سيارة العائلة'),
                ),
                validator: (x) => (x ?? '').trim().isEmpty
                    ? tr(ctx, 'Enter a car name or label', 'أدخل اسم أو تسمية للسيارة')
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: plate,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: tr(ctx, 'Plate Number *', 'رقم اللوحة *')),
                validator: (x) => (x ?? '').trim().isEmpty
                    ? tr(ctx, 'Enter a plate number', 'أدخل رقم اللوحة')
                    : null,
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: make,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Make (optional)', 'الشركة (اختياري)'),
                      hintText: tr(ctx, 'Tesla', 'تسلا'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: model,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Model (optional)', 'الموديل (اختياري)'),
                      hintText: tr(ctx, 'Model 3', 'موديل 3'),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: year,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Year (optional)', 'السنة (اختياري)'),
                      hintText: '2025',
                      counterText: '',
                    ),
                    validator: (x) {
                      final t = (x ?? '').trim();
                      if (t.isEmpty) return null;
                      final n = int.tryParse(t);
                      return n == null || n < 1990 || n > 2035
                          ? tr(ctx, 'Enter 1990–2035', 'أدخل سنة بين 1990 و2035')
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: color,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr(ctx, 'Color (optional)', 'اللون (اختياري)'),
                      hintText: tr(ctx, 'White', 'أبيض'),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: connector,
                decoration: InputDecoration(labelText: tr(ctx, 'Connector *', 'نوع الموصل *')),
                items: kConnectors.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (c) { if (c != null) connector = c; },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: cap,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: tr(ctx, 'Battery Capacity (kWh) *', 'سعة البطارية (ك.و.س) *')),
                validator: (x) {
                  final n = double.tryParse(x ?? '');
                  return n == null || !n.isFinite || n <= 0
                      ? tr(ctx, 'Enter a positive capacity', 'أدخل سعة بطارية موجبة')
                      : null;
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Set as default', 'تعيين كافتراضية')),
                value: isDefault,
                onChanged: v?.isDefault == true ? null : (x) => setS(() => isDefault = x),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'Cancel', 'إلغاء'))),
            FilledButton(
              onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); },
              child: Text(tr(ctx, 'Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _run(() async {
        final kwh = double.parse(cap.text.trim());
        final parsedYear = year.text.trim().isEmpty ? null : int.parse(year.text.trim());
        if (v == null) {
          await service.addVehicle(
            label: carName.text,
            plate: plate.text,
            make: make.text,
            model: model.text,
            year: parsedYear,
            color: color.text,
            connector: connector,
            batteryKWh: kwh,
            isDefault: isDefault,
          );
        } else {
          await service.updateVehicle(
            v.vehicleId,
            label: carName.text,
            plate: plate.text,
            make: make.text,
            model: model.text,
            year: parsedYear,
            color: color.text,
            connector: connector,
            batteryKWh: kwh,
          );
          if (isDefault && !v.isDefault) await service.setDefaultVehicle(v.vehicleId);
        }
      });
    }
    for (final c in [carName, plate, make, model, year, color, cap]) {
      c.dispose();
    }
  }

  Future<void> _paymentDialog(bool first) async {
    final form = GlobalKey<FormState>();
    final label = TextEditingController(), last4 = TextEditingController();
    var isDefault = first, failOnce = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(tr(ctx, 'Add Simulated Card', 'إضافة بطاقة تجريبية')),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(tr(ctx, 'Use a fictional card label and four test digits.', 'استخدم اسم بطاقة تجريبي وآخر أربعة أرقام تجريبية.')),
              const SizedBox(height: 12),
              TextFormField(
                controller: label,
                decoration: InputDecoration(labelText: tr(ctx, 'Card Label', 'اسم البطاقة')),
                validator: (x) => (x ?? '').trim().isEmpty ? tr(ctx, 'Enter a label', 'أدخل اسم البطاقة') : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: last4,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: InputDecoration(labelText: tr(ctx, 'Last Four Test Digits', 'آخر أربعة أرقام تجريبية')),
                validator: (x) => RegExp(r'^\d{4}$').hasMatch(x ?? '') ? null : tr(ctx, 'Enter four digits', 'أدخل أربعة أرقام'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Set as default', 'تعيين كافتراضية')),
                value: isDefault,
                onChanged: (x) => setS(() => isDefault = x),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(tr(ctx, 'Simulate first payment failure', 'محاكاة فشل أول عملية دفع')),
                value: failOnce,
                onChanged: (x) => setS(() => failOnce = x),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr(ctx, 'Cancel', 'إلغاء'))),
            FilledButton(
              onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); },
              child: Text(tr(ctx, 'Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _run(() => service.addPaymentMethod(label: label.text, last4: last4.text, isDefault: isDefault, simulateFailFirst: failOnce));
    }
    label.dispose();
    last4.dispose();
  }

  Future<void> _remove(String name, Future<void> Function() task) async {
    if (await confirmDialog(
          context,
          tr(context, 'Remove $name?', 'إزالة $name؟'),
          cancel: tr(context, 'Cancel', 'إلغاء'),
          confirm: tr(context, 'Remove', 'إزالة'),
        ) &&
        mounted) {
      await _run(task);
    }
  }

  Future<void> deactivateAccount() async {
    final ok = await confirmDialog(
      context,
      tr(context, 'Deactivate Account?', 'تعطيل الحساب؟'),
      body: tr(
        context,
        'Cancel any active reservations first. You will be signed out and unable to sign back in until reactivated by an admin.',
        'قم بإلغاء أي حجوزات نشطة أولًا. سيتم تسجيل خروجك ولن تتمكن من الدخول حتى يعيد المشرف تفعيل حسابك.',
      ),
      cancel: tr(context, 'Keep Account', 'إبقاء الحساب'),
      confirm: tr(context, 'Deactivate', 'تعطيل'),
    );
    if (ok && mounted) await _run(service.deactivateAccount);
  }

  @override
  Widget build(BuildContext context) => LoadView(
    future: data,
    onRetry: _refresh,
    builder: (items) {
      final (vehicles, methods) = items;
      final p = widget.profile;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Text(tr(context, 'Profile', 'حسابي'), style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Surface(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const CircleAvatar(backgroundColor: Color(0xffffe2cd), child: Icon(Icons.person_outline, color: orange)),
            title: Text(p.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text([p.email, if (p.phone?.isNotEmpty == true) p.phone!].join('\n')),
          ),
        ),
        const SizedBox(height: 14),
        Surface(
          child: Column(children: [
            _section(tr(context, 'My Vehicles', 'مركباتي'), tr(context, 'Add Vehicle', 'إضافة مركبة'), () => _vehicleDialog(first: vehicles.isEmpty)),
            if (vehicles.isEmpty) ListTile(title: Text(tr(context, 'No vehicles added.', 'لم تتم إضافة أي مركبة.'))),
            for (final v in vehicles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.directions_car_outlined, color: orange),
                title: Text(v.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([
                  if (v.label.trim().isNotEmpty) v.plateNumber,
                  if (v.specsSummary != null) v.specsSummary!,
                  '${v.connectorType} · ${v.batteryCapacity.toStringAsFixed(1)} ${kwhUnit(context)}${v.isDefault ? ' · ${tr(context, 'Default', 'افتراضية')}' : ''}',
                ].join('\n')),
                isThreeLine: v.specsSummary != null,
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (a) {
                    if (a == 'edit') _vehicleDialog(v: v);
                    if (a == 'default') _run(() => service.setDefaultVehicle(v.vehicleId));
                    if (a == 'remove') _remove(v.displayName, () => service.deleteVehicle(v.vehicleId));
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(value: 'edit', child: Text(tr(ctx, 'Edit', 'تعديل'))),
                    if (!v.isDefault) PopupMenuItem(value: 'default', child: Text(tr(ctx, 'Set as default', 'تعيين كافتراضية'))),
                    PopupMenuItem(value: 'remove', child: Text(tr(ctx, 'Remove', 'إزالة'))),
                  ],
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Surface(
          child: Column(children: [
            _section(tr(context, 'Simulated Payment Methods', 'وسائل الدفع التجريبية'), tr(context, 'Add Card', 'إضافة بطاقة'), () => _paymentDialog(methods.isEmpty)),
            if (methods.isEmpty) ListTile(title: Text(tr(context, 'No simulated cards added.', 'لم تتم إضافة أي بطاقة.'))),
            for (final m in methods)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.credit_card_outlined, color: orange),
                title: Text('${m.label} •••• ${m.last4}'),
                subtitle: m.isDefault ? Text(tr(context, 'Default', 'افتراضية')) : null,
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (a) => a == 'default'
                      ? _run(() => service.setDefaultPaymentMethod(m.paymentMethodId))
                      : _remove(tr(context, 'card ending in ${m.last4}', 'البطاقة المنتهية بـ ${m.last4}'), () => service.deletePaymentMethod(m.paymentMethodId)),
                  itemBuilder: (ctx) => [
                    if (!m.isDefault) PopupMenuItem(value: 'default', child: Text(tr(ctx, 'Set as default', 'تعيين كافتراضية'))),
                    PopupMenuItem(value: 'remove', child: Text(tr(ctx, 'Remove', 'إزالة'))),
                  ],
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Surface(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history, color: orange),
            title: Text(tr(context, 'Charging & Booking History', 'سجل الشحن والحجوزات')),
            trailing: Icon(trailingChevron(context)),
            onTap: () => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
        ),
        const SizedBox(height: 14),
        Surface(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.language, color: orange),
            title: Text(tr(context, 'Arabic (العربية)', 'اللغة العربية')),
            subtitle: Text(tr(context, 'Switch app interface to Arabic', 'التبديل إلى اللغة الإنجليزية')),
            value: isArabic(context),
            onChanged: (ar) => appLocale.value = Locale(ar ? 'ar' : 'en'),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: busy ? null : () => _run(service.signOut),
          icon: const Icon(Icons.logout),
          label: Text(tr(context, 'Sign Out', 'تسجيل الخروج')),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: busy ? null : deactivateAccount,
          style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
          icon: const Icon(Icons.person_off_outlined),
          label: Text(tr(context, 'Deactivate Account', 'تعطيل الحساب')),
        ),
      ]);
    },
  );

  Widget _section(String title, String action, VoidCallback cb) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900))),
    TextButton(onPressed: busy ? null : cb, child: Text(action)),
  ]);
}
