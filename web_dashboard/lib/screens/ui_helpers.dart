import 'package:material_ui/material_ui.dart';

const kOrange = Color(0xffff6208);
const kCream = Color(0xfffff7f1);
const kEspresso = Color(0xff471707);

ThemeData dashboardTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: kOrange),
  scaffoldBackgroundColor: kCream,
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xffefe2d9)),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    isDense: true,
  ),
);

String formatMoney(double v) => '${v.toStringAsFixed(2)} SAR';
String formatKwh(double v) => '${v.toStringAsFixed(1)} kWh';
String formatPct(double v) => '${v.toStringAsFixed(1)}%';
String _p2(int n) => n.toString().padLeft(2, '0');
String formatDate(DateTime d) {
  final l = d.toLocal();
  return '${l.year}-${_p2(l.month)}-${_p2(l.day)}';
}
String formatDateTime(DateTime d) {
  final l = d.toLocal();
  return '${formatDate(l)} ${_p2(l.hour)}:${_p2(l.minute)}';
}

String? validateRequired(String? v, [String msg = 'Required']) =>
    (v ?? '').trim().isEmpty ? msg : null;
String? validateLat(String? v) {
  final n = double.tryParse((v ?? '').trim());
  return (n == null || n < -90 || n > 90) ? 'Latitude must be -90..90' : null;
}
String? validateLng(String? v) {
  final n = double.tryParse((v ?? '').trim());
  return (n == null || n < -180 || n > 180) ? 'Longitude must be -180..180' : null;
}
String? validatePositivePrice(String? v) {
  final n = double.tryParse((v ?? '').trim());
  return (n == null || !n.isFinite || n <= 0) ? 'Enter a price > 0' : null;
}

void notifyUser(BuildContext context, Object message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message is String ? message : message.toString().replaceFirst('Exception: ', '')),
    ));

Future<bool> runAction(BuildContext context, Future<void> Function() fn, {String? ok}) async {
  try {
    await fn();
    if (ok != null && context.mounted) notifyUser(context, ok);
    return true;
  } catch (e) {
    if (context.mounted) notifyUser(context, e);
    return false;
  }
}

Future<bool> confirmDialog(BuildContext context, String title, {String? body, String action = 'Confirm'}) async =>
    (await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    )) == true;

Widget pageHeader(BuildContext context, String title, {List<Widget> actions = const [], VoidCallback? onRefresh}) =>
    Row(children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: kEspresso)),
      ),
      ...actions,
      if (onRefresh != null) IconButton(tooltip: 'Refresh', onPressed: onRefresh, icon: const Icon(Icons.refresh)),
    ]);

Widget kpiRow(List<KpiCard> cards) => Wrap(
  spacing: 12,
  runSpacing: 12,
  children: [for (final c in cards) SizedBox(width: 225, child: c)],
);

Widget simpleTable(List<String> headers, List<List<Widget>> rows, {Set<int> numeric = const {}}) => Card(
  child: SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      columns: [for (var i = 0; i < headers.length; i++) DataColumn(label: Text(headers[i]), numeric: numeric.contains(i))],
      rows: [for (final r in rows) DataRow(cells: [for (final c in r) DataCell(c)])],
    ),
  ),
);

Widget stringDropdown(String label, String value, List<String> items, ValueChanged<String> onChanged) =>
    DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [for (final s in items) DropdownMenuItem(value: s, child: Text(s))],
      onChanged: (v) { if (v != null) onChanged(v); },
    );

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Active' || 'Available' || 'Paid' || 'Completed' => Colors.green.shade800,
      'Reserved' || 'Confirmed' => Colors.blue.shade800,
      'Occupied' || 'Maintenance' || 'CheckedIn' => Colors.deepOrange.shade800,
      'OutOfService' || 'Suspended' || 'Inactive' || 'Failed' || 'Cancelled' || 'Expired' => Colors.red.shade800,
      _ => Colors.brown.shade700,
    };
    return Chip(
      label: Text(status == 'OutOfService' ? 'Out of Service' : status),
      labelStyle: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class KpiCard extends StatelessWidget {
  const KpiCard({super.key, required this.title, required this.value, required this.icon, this.accent = kOrange});
  final String title, value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        CircleAvatar(backgroundColor: accent.withValues(alpha: 0.12), foregroundColor: accent, child: Icon(icon)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800, color: kEspresso)),
          ]),
        ),
      ]),
    ),
  );
}

class LoadView<T> extends StatelessWidget {
  const LoadView({super.key, required this.future, required this.onRetry, required this.builder});
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done && !snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snap.hasError) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(snap.error.toString(), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ]),
        );
      }
      return builder(snap.data as T);
    },
  );
}
