import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

const orange = Color(0xffff6208);
const cream = Color(0xfffff7f1);
const espresso = Color(0xff471707);
const warmGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xff591907), Color(0xffa9340a), orange, Color(0xffffc394)],
);

/// App language notifier (`en` or `ar`) [NFR-1].
final appLocale = ValueNotifier<Locale>(const Locale('en'));

bool isArabic(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'ar' ||
    appLocale.value.languageCode == 'ar';

String tr(BuildContext context, String en, String ar) =>
    isArabic(context) ? ar : en;

IconData trailingChevron(BuildContext context) =>
    isArabic(context) ? Icons.chevron_left : Icons.chevron_right;

/// Exact 2-decimal session cost calculation [CHG-4].
double calculateSessionCost(double kwh, double ratePerKWh) =>
    double.parse((kwh * ratePerKWh).toStringAsFixed(2));

/// Estimates the slot duration needed for a target energy (kWh) reservation.
/// Uses ~50 kW for DC fast chargers and ~11 kW for AC chargers, rounded up to
/// 15-minute increments (minimum 30 min, maximum 6 hours).
Duration estimateEnergyDuration(double targetKWh, String currentType) {
  final kw = currentType.toUpperCase() == 'DC' ? 50.0 : 11.0;
  final rawMinutes = (targetKWh / kw * 60).ceil();
  final stepped = ((rawMinutes + 14) ~/ 15) * 15;
  return Duration(minutes: stepped.clamp(30, 360));
}

ThemeData chargeTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(seedColor: orange),
  scaffoldBackgroundColor: cream,
  appBarTheme: const AppBarTheme(backgroundColor: cream, surfaceTintColor: Colors.transparent),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white.withValues(alpha: .92),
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
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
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
    Directionality(
      textDirection: TextDirection.ltr,
      child: Text.rich(TextSpan(
        style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: light ? Colors.white : espresso),
        children: const [TextSpan(text: 'Charge'), TextSpan(text: 'Spot', style: TextStyle(color: orange))],
      )),
    ),
  ]);
}

String statusLabel(BuildContext context, String status) => switch (status) {
  'Available' => tr(context, 'Available', 'متاح'),
  'Reserved' => tr(context, 'Reserved', 'محجوز'),
  'Occupied' => tr(context, 'Occupied', 'مشغول'),
  'OutOfService' => tr(context, 'Out of service', 'خارج الخدمة'),
  'Confirmed' => tr(context, 'Confirmed', 'مؤكد'),
  'CheckedIn' => tr(context, 'Checked in', 'قيد الشحن'),
  'Completed' => tr(context, 'Completed', 'مكتمل'),
  'Cancelled' => tr(context, 'Cancelled', 'ملغى'),
  'Expired' => tr(context, 'Expired', 'منتهي'),
  'Paid' => tr(context, 'Paid', 'مدفوع'),
  'Prepaid' => tr(context, 'Prepaid', 'مدفوع مسبقًا'),
  'Failed' => tr(context, 'Failed', 'فشل الدفع'),
  'Pending' => tr(context, 'Pending', 'قيد الانتظار'),
  _ => status,
};

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'Available' || 'Paid' || 'Prepaid' || 'Completed' => Colors.green.shade800,
      'Confirmed' || 'Reserved' => Colors.blue.shade800,
      'Occupied' || 'CheckedIn' => Colors.deepOrange.shade800,
      'OutOfService' || 'Failed' || 'Cancelled' || 'Expired' => Colors.red.shade800,
      _ => Colors.brown.shade700,
    };
    return Chip(
      label: Text(statusLabel(context, status)),
      labelStyle: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      backgroundColor: color.withValues(alpha: .10),
      visualDensity: VisualDensity.compact,
    );
  }
}

String money(double value, [BuildContext? context]) =>
    context != null && isArabic(context)
        ? '${value.toStringAsFixed(2)} ر.س'
        : '${value.toStringAsFixed(2)} SAR';

String distanceLabel(BuildContext context, double km) =>
    isArabic(context) ? '${km.toStringAsFixed(1)} كم' : '${km.toStringAsFixed(1)} km';

String kwhUnit(BuildContext context) => tr(context, 'kWh', 'ك.و.س');

String localDate(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatMediumDate(value.toLocal());

String localTime(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(value.toLocal()));

String localizeError(BuildContext context, Object error) {
  final raw = error is String
      ? error
      : error
          .toString()
          .replaceFirst(RegExp(r'^(Exception|Bad state|StateError):\s*'), '');
  if (!isArabic(context)) return raw;
  final low = raw.toLowerCase();
  if (low.contains('location services are off')) {
    return 'خدمات الموقع متوقفة. اختر منطقة يدويًا.';
  }
  if (low.contains('location access is unavailable')) {
    return 'صلاحية الموقع غير متاحة. اختر منطقة يدويًا.';
  }
  if (low.contains('could not detect your gps location')) {
    return 'تعذر تحديد موقعك عبر GPS في الوقت المحدد. اختر منطقة يدويًا.';
  }
  if (low.contains('overlaps an existing reservation') || low.contains('overlaps another booking')) {
    return 'الوقت المحدد يتعارض مع حجز آخر.';
  }
  if (low.contains('invalid reservation time') || low.contains('invalid new time')) {
    return 'الفترة الزمنية المحددة غير صالحة.';
  }
  if (low.contains('expired after check-in')) {
    return 'انتهت صلاحية الحجز بعد فترة السماح لتسجيل الوصول.';
  }
  if (low.contains('check-in not allowed right now')) {
    return 'لا يمكن تسجيل الوصول الآن. يمكنك تسجيل الوصول قبل 10 دقائق من موعد البدء.';
  }
  if (low.contains('reservation not found')) {
    return 'لم يتم العثور على الحجز.';
  }
  if (low.contains('not ready for check-in') || low.contains('unavailable or out of service')) {
    return 'الشاحن أو المحطة غير متاح حاليًا.';
  }
  if (low.contains('only available chargers can start a walk-in')) {
    return 'يمكن بدء الشحن الفوري فقط على الشواحن المتاحة.';
  }
  if (low.contains('upcoming reservation within 30 minutes')) {
    return 'يوجد حجز قادم على هذا الشاحن خلال 30 دقيقة.';
  }
  if (low.contains('connector is incompatible')) {
    return 'نوع الموصل غير متوافق مع مركبتك.';
  }
  if (low.contains('no saved payment method') || low.contains('saved payment method')) {
    return 'أضف بطاقة دفع محفوظة في حسابي أولًا.';
  }
  if (low.contains('invalid login credentials')) {
    return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
  }
  if (low.contains('active driver account is required') || low.contains('active driver account required')) {
    return 'يتطلب حساب سائق نشط.';
  }
  if (low.contains('cancel active reservations before deactivating')) {
    return 'يرجى إلغاء حجوزاتك النشطة قبل تعطيل الحساب.';
  }
  if (low.contains('end your active charging session before deactivating')) {
    return 'يرجى إنهاء جلسة الشحن النشطة قبل تعطيل الحساب.';
  }
  if (low.contains('can no longer be cancelled')) {
    return 'لم يعد بالإمكان إلغاء هذا الحجز.';
  }
  if (low.contains('please sign in')) {
    return 'يرجى تسجيل الدخول أولًا.';
  }
  return raw;
}

void notifyUser(BuildContext context, Object message) => ScaffoldMessenger.of(context).showSnackBar(
  SnackBar(content: Text(localizeError(context, message))),
);

Future<void> openInGoogleMaps(
  BuildContext context, {
  required double latitude,
  required double longitude,
  String? label,
}) async {
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '$latitude,$longitude',
  });
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      notifyUser(context, tr(context, 'Could not open Google Maps.', 'تعذر فتح خرائط جوجل.'));
    }
  } catch (e) {
    if (context.mounted) notifyUser(context, e);
  }
}

Future<bool> confirmDialog(
  BuildContext context,
  String title, {
  String? body,
  String? cancel,
  String? confirm,
}) async =>
    (await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: body == null ? null : Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancel ?? tr(ctx, 'Keep', 'إبقاء')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm ?? tr(ctx, 'Confirm', 'تأكيد')),
          ),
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
              Text(localizeError(context, snap.error!), textAlign: TextAlign.center),
              TextButton(onPressed: onRetry, child: Text(tr(context, 'Retry', 'إعادة المحاولة'))),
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
    confirmText: tr(context, 'Next', 'التالي'),
    cancelText: tr(context, 'Cancel', 'إلغاء'),
    helpText: tr(context, 'Select reservation date', 'اختر تاريخ الحجز'),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(safe),
    confirmText: tr(context, 'Confirm', 'تأكيد'),
    cancelText: tr(context, 'Back', 'رجوع'),
    helpText: tr(context, 'Select start time', 'اختر وقت البدء'),
  );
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
