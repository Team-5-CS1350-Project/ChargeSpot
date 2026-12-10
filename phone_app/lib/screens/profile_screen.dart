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

  Future<(List<Vehicle>, List<PaymentMethod>)> _load() => (service.getVehicles(), service.getPaymentMethods()).wait;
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
    final plate = TextEditingController(text: v?.plateNumber), cap = TextEditingController(text: v?.batteryCapacity.toString());
    var connector = v?.connectorType ?? kConnectors.first, isDefault = v?.isDefault ?? first;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(v == null ? 'Add Vehicle' : 'Edit Vehicle'),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: plate,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'Plate Number'),
                validator: (x) => (x ?? '').trim().isEmpty ? 'Enter a plate number' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: connector,
                decoration: const InputDecoration(labelText: 'Connector'),
                items: kConnectors.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                onChanged: (c) { if (c != null) connector = c; },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: cap,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Battery Capacity (kWh)'),
                validator: (x) { final n = double.tryParse(x ?? ''); return n == null || !n.isFinite || n <= 0 ? 'Enter a positive capacity' : null; },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Set as default'),
                value: isDefault,
                onChanged: v?.isDefault == true ? null : (x) => setS(() => isDefault = x),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _run(() async {
        final kwh = double.parse(cap.text);
        if (v == null) {
          await service.addVehicle(plate: plate.text, connector: connector, batteryKWh: kwh, isDefault: isDefault);
        } else {
          await service.updateVehicle(v.vehicleId, plate: plate.text, connector: connector, batteryKWh: kwh);
          if (isDefault && !v.isDefault) await service.setDefaultVehicle(v.vehicleId);
        }
      });
    }
    plate.dispose();
    cap.dispose();
  }

  Future<void> _paymentDialog(bool first) async {
    final form = GlobalKey<FormState>();
    final label = TextEditingController(), last4 = TextEditingController();
    var isDefault = first, failOnce = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Simulated Card'),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Use a fictional card label and four test digits.'),
              const SizedBox(height: 12),
              TextFormField(controller: label, decoration: const InputDecoration(labelText: 'Card Label'), validator: (x) => (x ?? '').trim().isEmpty ? 'Enter a label' : null),
              const SizedBox(height: 10),
              TextFormField(
                controller: last4,
                keyboardType: TextInputType.number,
                maxLength: 4,
                decoration: const InputDecoration(labelText: 'Last Four Test Digits'),
                validator: (x) => RegExp(r'^\d{4}$').hasMatch(x ?? '') ? null : 'Enter four digits',
              ),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Set as default'), value: isDefault, onChanged: (x) => setS(() => isDefault = x)),
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Simulate first payment failure'), value: failOnce, onChanged: (x) => setS(() => failOnce = x)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('Save')),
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
    if (await confirmDialog(context, 'Remove $name?', confirm: 'Remove') && mounted) await _run(task);
  }

  Future<void> deactivateAccount() async {
    final ok = await confirmDialog(
      context,
      'Deactivate Account?',
      body: 'Cancel any active reservations first. You will be signed out and unable to sign back in until reactivated by an admin.',
      cancel: 'Keep Account',
      confirm: 'Deactivate',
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
        Text('Profile', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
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
            _section('My Vehicles', 'Add Vehicle', () => _vehicleDialog(first: vehicles.isEmpty)),
            if (vehicles.isEmpty) const ListTile(title: Text('No vehicles added.')),
            for (final v in vehicles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.directions_car_outlined, color: orange),
                title: Text(v.plateNumber),
                subtitle: Text('${v.connectorType} · ${v.batteryCapacity.toStringAsFixed(1)} kWh${v.isDefault ? ' · Default' : ''}'),
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (a) {
                    if (a == 'edit') _vehicleDialog(v: v);
                    if (a == 'default') _run(() => service.setDefaultVehicle(v.vehicleId));
                    if (a == 'remove') _remove(v.plateNumber, () => service.deleteVehicle(v.vehicleId));
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (!v.isDefault) const PopupMenuItem(value: 'default', child: Text('Set as default')),
                    const PopupMenuItem(value: 'remove', child: Text('Remove')),
                  ],
                ),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Surface(
          child: Column(children: [
            _section('Simulated Payment Methods', 'Add Card', () => _paymentDialog(methods.isEmpty)),
            if (methods.isEmpty) const ListTile(title: Text('No simulated cards added.')),
            for (final m in methods)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.credit_card_outlined, color: orange),
                title: Text('${m.label} •••• ${m.last4}'),
                subtitle: m.isDefault ? const Text('Default') : null,
                trailing: PopupMenuButton<String>(
                  enabled: !busy,
                  onSelected: (a) => a == 'default'
                      ? _run(() => service.setDefaultPaymentMethod(m.paymentMethodId))
                      : _remove('card ending in ${m.last4}', () => service.deletePaymentMethod(m.paymentMethodId)),
                  itemBuilder: (_) => [
                    if (!m.isDefault) const PopupMenuItem(value: 'default', child: Text('Set as default')),
                    const PopupMenuItem(value: 'remove', child: Text('Remove')),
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
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => const HistoryScreen())),
          ),
        ),
        const SizedBox(height: 14),
        Surface(
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.language, color: orange),
            title: Text(tr(context, 'Arabic (العربية)', 'اللغة العربية')),
            value: isArabic(context),
            onChanged: (ar) => appLocale.value = Locale(ar ? 'ar' : 'en'),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(onPressed: busy ? null : () => _run(service.signOut), icon: const Icon(Icons.logout), label: Text(tr(context, 'Sign Out', 'تسجيل الخروج'))),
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
