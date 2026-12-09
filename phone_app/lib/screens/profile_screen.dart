import 'package:flutter/material.dart';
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
  late Future<(List<Vehicle>, List<PaymentMethod>)> data = load();
  bool busy = false;

  Future<(List<Vehicle>, List<PaymentMethod>)> load() =>
      (service.getVehicles(), service.getPaymentMethods()).wait;

  void refresh() => setState(() => data = load());

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await task();
      if (mounted) refresh();
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> vehicleForm({Vehicle? vehicle, bool first = false}) async {
    final result = await showDialog<_VehicleInput>(
      context: context,
      builder: (_) => _VehicleDialog(vehicle: vehicle, first: first),
    );
    if (result == null || !mounted) return;
    await run(() async {
      if (vehicle == null) {
        await service.addVehicle(
          plate: result.plate,
          connector: result.connector,
          batteryKWh: result.capacity,
          isDefault: result.isDefault,
        );
      } else {
        await service.updateVehicle(
          vehicle.vehicleId,
          plate: result.plate,
          connector: result.connector,
          batteryKWh: result.capacity,
        );
        if (result.isDefault && !vehicle.isDefault) {
          await service.setDefaultVehicle(vehicle.vehicleId);
        }
      }
    });
  }

  Future<void> paymentForm(bool first) async {
    final result = await showDialog<_PaymentInput>(
      context: context,
      builder: (_) => _PaymentDialog(first: first),
    );
    if (result == null || !mounted) return;
    await run(() async {
      await service.addPaymentMethod(
        label: result.label,
        last4: result.last4,
        isDefault: result.isDefault,
        simulateFailFirst: result.failOnce,
      );
    });
  }

  Future<void> remove(String name, Future<void> Function() task) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove $name?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (answer == true && mounted) await run(task);
  }

  @override
  Widget build(BuildContext context) => LoadView(
    future: data,
    onRetry: refresh,
    builder: (items) {
      final (vehicles, methods) = items;
      final profile = widget.profile;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Profile',
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          Surface(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xffffe2cd),
                child: Icon(Icons.person_outline, color: orange),
              ),
              title: Text(
                profile.fullName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                [
                  profile.email,
                  if (profile.phone != null && profile.phone!.isNotEmpty)
                    profile.phone!,
                ].join('\n'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Surface(
            child: Column(
              children: [
                sectionTitle(
                  'My Vehicles',
                  'Add Vehicle',
                  () => vehicleForm(first: vehicles.isEmpty),
                ),
                if (vehicles.isEmpty)
                  const ListTile(title: Text('No vehicles added.')),
                for (final vehicle in vehicles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.directions_car_outlined,
                      color: orange,
                    ),
                    title: Text(vehicle.plateNumber),
                    subtitle: Text(
                      '${vehicle.connectorType} · ${vehicle.batteryCapacity.toStringAsFixed(1)} kWh'
                      '${vehicle.isDefault ? ' · Default' : ''}',
                    ),
                    trailing: PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (action) {
                        switch (action) {
                          case 'edit':
                            vehicleForm(vehicle: vehicle);
                          case 'default':
                            run(
                              () =>
                                  service.setDefaultVehicle(vehicle.vehicleId),
                            );
                          case 'remove':
                            remove(
                              vehicle.plateNumber,
                              () => service.deleteVehicle(vehicle.vehicleId),
                            );
                        }
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: Text('Edit')),
                        if (!vehicle.isDefault)
                          const PopupMenuItem(
                            value: 'default',
                            child: Text('Set as default'),
                          ),
                        const PopupMenuItem(
                          value: 'remove',
                          child: Text('Remove'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Surface(
            child: Column(
              children: [
                sectionTitle(
                  'Simulated Payment Methods',
                  'Add Card',
                  () => paymentForm(methods.isEmpty),
                ),
                if (methods.isEmpty)
                  const ListTile(title: Text('No simulated cards added.')),
                for (final method in methods)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.credit_card_outlined,
                      color: orange,
                    ),
                    title: Text('${method.label} •••• ${method.last4}'),
                    subtitle: method.isDefault ? const Text('Default') : null,
                    trailing: PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (action) {
                        if (action == 'default') {
                          run(
                            () => service.setDefaultPaymentMethod(
                              method.paymentMethodId,
                            ),
                          );
                        } else {
                          remove(
                            'card ending in ${method.last4}',
                            () => service.deletePaymentMethod(
                              method.paymentMethodId,
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        if (!method.isDefault)
                          const PopupMenuItem(
                            value: 'default',
                            child: Text('Set as default'),
                          ),
                        const PopupMenuItem(
                          value: 'remove',
                          child: Text('Remove'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Surface(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history, color: orange),
              title: const Text('Charging & Booking History'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => const HistoryScreen()),
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: busy ? null : () => run(service.signOut),
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
        ],
      );
    },
  );

  Widget sectionTitle(String title, String action, VoidCallback callback) =>
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          TextButton(onPressed: busy ? null : callback, child: Text(action)),
        ],
      );
}

typedef _VehicleInput = ({
  String plate,
  String connector,
  double capacity,
  bool isDefault,
});
typedef _PaymentInput = ({
  String label,
  String last4,
  bool isDefault,
  bool failOnce,
});

class _VehicleDialog extends StatefulWidget {
  const _VehicleDialog({this.vehicle, required this.first});
  final Vehicle? vehicle;
  final bool first;
  @override
  State<_VehicleDialog> createState() => _VehicleDialogState();
}

class _VehicleDialogState extends State<_VehicleDialog> {
  final form = GlobalKey<FormState>();
  late final plate = TextEditingController(text: widget.vehicle?.plateNumber);
  late final capacity = TextEditingController(
    text: widget.vehicle?.batteryCapacity.toString(),
  );
  late String connector = widget.vehicle?.connectorType ?? kConnectors.first;
  late bool isDefault = widget.vehicle?.isDefault ?? widget.first;

  @override
  void dispose() {
    plate.dispose();
    capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.vehicle == null ? 'Add Vehicle' : 'Edit Vehicle'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: plate,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Plate Number'),
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'Enter a plate number' : null,
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: connector,
            decoration: const InputDecoration(labelText: 'Connector'),
            items: kConnectors
                .map(
                  (value) => DropdownMenuItem(value: value, child: Text(value)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) connector = value;
            },
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: capacity,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Battery Capacity (kWh)',
            ),
            validator: (value) {
              final number = double.tryParse(value ?? '');
              return number == null || !number.isFinite || number <= 0
                  ? 'Enter a positive capacity'
                  : null;
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Set as default'),
            value: isDefault,
            onChanged: widget.vehicle?.isDefault == true
                ? null
                : (value) => setState(() => isDefault = value),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, (
              plate: plate.text,
              connector: connector,
              capacity: double.parse(capacity.text),
              isDefault: isDefault,
            ));
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.first});
  final bool first;
  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final form = GlobalKey<FormState>();
  final label = TextEditingController();
  final last4 = TextEditingController();
  late bool isDefault = widget.first;
  bool failOnce = false;

  @override
  void dispose() {
    label.dispose();
    last4.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add Simulated Card'),
    scrollable: true,
    content: Form(
      key: form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Use a fictional card label and four test digits.'),
          const SizedBox(height: 12),
          TextFormField(
            controller: label,
            decoration: const InputDecoration(labelText: 'Card Label'),
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'Enter a label' : null,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: last4,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: const InputDecoration(
              labelText: 'Last Four Test Digits',
            ),
            validator: (value) => RegExp(r'^\d{4}$').hasMatch(value ?? '')
                ? null
                : 'Enter four digits',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Set as default'),
            value: isDefault,
            onChanged: (value) => setState(() => isDefault = value),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Simulate first payment failure'),
            value: failOnce,
            onChanged: (value) => setState(() => failOnce = value),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (form.currentState!.validate()) {
            Navigator.pop(context, (
              label: label.text,
              last4: last4.text,
              isDefault: isDefault,
              failOnce: failOnce,
            ));
          }
        },
        child: const Text('Save'),
      ),
    ],
  );
}
