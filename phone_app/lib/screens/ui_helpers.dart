import 'package:material_ui/material_ui.dart';

const orange = Color(0xffff6208);
const cream = Color(0xfffff7f1);
const espresso = Color(0xff471707);
const warmGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff591907), Color(0xffa9340a), orange, Color(0xffffc394)],
);

/// Optional Arabic language toggle [NFR-1].
final appLocale = ValueNotifier<Locale>(const Locale('en'));
bool isArabic(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'ar' ||
    appLocale.value.languageCode == 'ar';
String tr(BuildContext context, String en, String ar) =>
    isArabic(context) ? ar : en;

/// Exact 2-decimal session cost calculation [CHG-4].
double calculateSessionCost(double kwh, double ratePerKWh) =>
    double.parse((kwh * ratePerKWh).toStringAsFixed(2));

ThemeData chargeTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: orange),
  scaffoldBackgroundColor: cream,
  appBarTheme: const AppBarTheme(backgroundColor: cream, surfaceTintColor: Colors.transparent),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white.withValues(alpha: .8),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: Color(0xffded4cd)),
    ),
  ),
);

class ChargeButton extends StatelessWidget {
  const ChargeButton(this.label, this.onPressed, {super.key, this.icon});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: onPressed == null
          ? null
          : const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffff740b), Color(0xffd63800)]),
      borderRadius: BorderRadius.circular(16),
    ),
    child: SizedBox(
      width: double.infinity,
      height: 50,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.black12,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        ]),
      ),
    ),
  );
}

class Surface extends StatelessWidget {
  const Surface({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: const Color(0xfffffcf9),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xffefe2d9)),
      boxShadow: const [BoxShadow(color: Color(0x107a3518), blurRadius: 10, offset: Offset(0, 4))],
    ),
    child: child,
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.light = false});
  final bool light;

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
    Icon(Icons.electric_bolt_rounded, size: 62, color: light ? Colors.white : orange),
    Text.rich(TextSpan(
      style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: light ? Colors.white : espresso),
      children: const [TextSpan(text: 'Charge'), TextSpan(text: 'Spot', style: TextStyle(color: orange))],
    )),
  ]);
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Available' || 'Paid' || 'Completed' => Colors.green.shade800,
      'Confirmed' || 'Reserved' => Colors.blue.shade800,
      'Occupied' || 'CheckedIn' => Colors.deepOrange.shade800,
      'OutOfService' || 'Failed' || 'Cancelled' || 'Expired' => Colors.red.shade800,
      _ => Colors.brown.shade700,
    };
    return Chip(
      label: Text(status == 'OutOfService' ? 'Out of service' : status),
      labelStyle: TextStyle(color: color, fontSize: 12),
      side: BorderSide.none,
      backgroundColor: color.withValues(alpha: .10),
      visualDensity: VisualDensity.compact,
    );
  }
}

String money(double value) => '${value.toStringAsFixed(2)} SAR';
String localDate(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatMediumDate(value.toLocal());
String localTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(value.toLocal()));

void notifyUser(BuildContext context, Object message) => ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text(message is String ? message : message.toString().replaceFirst('Exception: ', ''))),
);

Future<bool> confirmDialog(
  BuildContext context,
  String title, {
  String? body,
  String cancel = 'Keep',
  String confirm = 'Confirm',
}) async =>
    (await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
        ],
      ),
    )) == true;

class LoadView<T> extends StatelessWidget {
  const LoadView({super.key, required this.future, required this.onRetry, required this.builder});
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T) builder;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done && !snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snap.hasError) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(snap.error.toString(), textAlign: TextAlign.center),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ]),
          ),
        );
      }
      return builder(snap.data as T);
    },
  );
}

Future<DateTime?> pickStart(BuildContext context, [DateTime? initial]) async {
  final now = DateTime.now();
  final proposed = initial?.toLocal() ?? now.add(const Duration(hours: 1));
  final safe = proposed.isBefore(now) ? now : proposed;
  final date = await showDatePicker(
    context: context,
    firstDate: DateUtils.dateOnly(now),
    lastDate: now.add(const Duration(days: 90)),
    initialDate: safe,
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(safe));
  return time == null ? null : DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class ChargeHero extends StatelessWidget {
  const ChargeHero({super.key});
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/charging.jpg',
    fit: BoxFit.cover,
    alignment: const Alignment(-.22, 0),
    excludeFromSemantics: true,
  );
}
