import 'package:material_ui/material_ui.dart';
import '../services/auth_profile_service.dart';
import 'ui_helpers.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.recovering = false, this.onRecovered});
  final bool recovering;
  final VoidCallback? onRecovered;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final service = AuthProfileService();
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), phone = TextEditingController();
  final email = TextEditingController(), password = TextEditingController(), confirmation = TextEditingController();
  int page = 0;
  bool hidden = true, busy = false;

  @override
  void dispose() {
    for (final c in [name, phone, email, password, confirmation]) { c.dispose(); }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!form.currentState!.validate() || busy) return;
    setState(() => busy = true);
    try {
      if (widget.recovering) {
        await service.updatePassword(password.text);
        if (mounted) widget.onRecovered?.call();
      } else if (page == 3) {
        final profile = await service.registerDriver(
          fullName: name.text,
          email: email.text,
          password: password.text,
          phone: phone.text.trim().isEmpty ? null : phone.text.trim(),
        );
        if (profile == null && mounted) {
          setState(() => page = 2);
          notifyUser(context, tr(context, 'Check your email to confirm your account.', 'تحقق من بريدك الإلكتروني لتأكيد حسابك.'));
        }
      } else {
        await service.signIn(email.text, password.text);
      }
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _reset() async {
    final addr = email.text.trim();
    if (!RegExp(r'^[^ @]+@[^ @]+\.[^ @]+$').hasMatch(addr)) {
      return notifyUser(context, tr(context, 'Enter your email address first.', 'أدخل بريدك الإلكتروني أولًا.'));
    }
    setState(() => busy = true);
    try {
      await service.sendPasswordReset(addr);
      if (mounted) notifyUser(context, tr(context, 'Check your inbox for the password reset link.', 'تحقق من بريدك للحصول على رابط إعادة تعيين كلمة المرور.'));
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _langButton({bool light = false}) => TextButton.icon(
    onPressed: () {
      final nextAr = !isArabic(context);
      appLocale.value = Locale(nextAr ? 'ar' : 'en');
    },
    style: light ? TextButton.styleFrom(foregroundColor: Colors.white) : null,
    icon: const Icon(Icons.language, size: 18),
    label: Text(isArabic(context) ? 'English' : 'العربية'),
  );

  Widget _field(
    TextEditingController c,
    String label,
    IconData icon, {
    bool secret = false,
    bool isEmail = false,
    bool isPhone = false,
    bool optional = false,
    String? Function(String)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: c,
      enabled: !busy,
      obscureText: secret && hidden,
      keyboardType: isEmail ? TextInputType.emailAddress : (isPhone ? TextInputType.phone : TextInputType.text),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: secret
            ? IconButton(
                tooltip: hidden ? tr(context, 'Show password', 'إظهار كلمة المرور') : tr(context, 'Hide password', 'إخفاء كلمة المرور'),
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              )
            : null,
      ),
      validator: (v) {
        final text = v ?? '';
        if (optional && text.trim().isEmpty) return null;
        return check?.call(text) ?? (text.trim().isEmpty ? tr(context, 'Required', 'مطلوب') : null);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.recovering && page < 2) return _intro();
    final register = page == 3 && !widget.recovering, recovery = widget.recovering;
    return Scaffold(
      appBar: AppBar(
        leading: register ? BackButton(onPressed: busy ? null : () => setState(() => page = 2)) : null,
        actions: [_langButton()],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(26), children: [
              if (!register) ...[const Brand(), const SizedBox(height: 28)],
              Text(
                recovery
                    ? tr(context, 'Reset Password', 'إعادة تعيين كلمة المرور')
                    : (register ? tr(context, 'Create Account', 'إنشاء حساب') : tr(context, 'Welcome Back', 'مرحبًا بعودتك')),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              Text(
                recovery
                    ? tr(context, 'Enter your new password.', 'أدخل كلمة المرور الجديدة.')
                    : (register
                        ? tr(context, 'Join ChargeSpot and start charging your EV easily.', 'انضم إلى ChargeSpot وابدأ شحن مركبتك الكهربائية بسهولة.')
                        : tr(context, 'Sign in to your account', 'سجل الدخول إلى حسابك')),
              ),
              const SizedBox(height: 24),
              Form(
                key: form,
                child: Column(children: [
                  if (register) ...[
                    _field(name, tr(context, 'Full Name', 'الاسم الكامل'), Icons.person_outline),
                    _field(phone, tr(context, 'Phone (optional)', 'رقم الجوال (اختياري)'), Icons.phone_outlined, isPhone: true, optional: true),
                  ],
                  if (!recovery)
                    _field(
                      email,
                      tr(context, 'Email', 'البريد الإلكتروني'),
                      Icons.mail_outline,
                      isEmail: true,
                      check: (v) => RegExp(r'^[^ @]+@[^ @]+\.[^ @]+$').hasMatch(v.trim())
                          ? null
                          : tr(context, 'Enter a valid email', 'أدخل بريدًا إلكترونيًا صحيحًا'),
                    ),
                  _field(
                    password,
                    tr(context, 'Password', 'كلمة المرور'),
                    Icons.lock_outline,
                    secret: true,
                    check: (v) => (register || recovery) && v.length < 6
                        ? tr(context, 'Use at least 6 characters', 'استخدم 6 أحرف على الأقل')
                        : null,
                  ),
                  if (register || recovery)
                    _field(
                      confirmation,
                      tr(context, 'Confirm Password', 'تأكيد كلمة المرور'),
                      Icons.lock_outline,
                      secret: true,
                      check: (v) => v == password.text
                          ? null
                          : tr(context, 'Passwords do not match', 'كلمتا المرور غير متطابقتين'),
                    ),
                ]),
              ),
              if (!register && !recovery)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: busy ? null : _reset,
                    child: Text(tr(context, 'Forgot Password?', 'نسيت كلمة المرور؟')),
                  ),
                ),
              ChargeButton(
                busy
                    ? tr(context, 'Please wait…', 'يرجى الانتظار…')
                    : (recovery
                        ? tr(context, 'Update Password', 'تحديث كلمة المرور')
                        : (register ? tr(context, 'Sign Up', 'إنشاء الحساب') : tr(context, 'Sign In', 'تسجيل الدخول'))),
                busy ? null : _submit,
              ),
              if (!register && !recovery) ...[
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: busy ? null : () { confirmation.clear(); setState(() => page = 3); },
                    child: Text(tr(context, 'Don’t have an account?  Sign Up', 'ليس لديك حساب؟  إنشاء حساب')),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _intro() {
    final splash = page == 0;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: splash ? warmGradient : null),
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _langButton(light: splash),
                if (!splash)
                  TextButton(
                    onPressed: () => setState(() => page = 2),
                    child: Text(tr(context, 'Skip', 'تخطي')),
                  ),
              ],
            ),
            if (splash) ...[
              const Spacer(),
              const Brand(light: true),
              Center(
                child: Text(
                  tr(context, 'E V   C H A R G I N G   P L A T F O R M', 'منصة شحن المركبات الكهربائية'),
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              const Spacer(),
            ],
            Expanded(flex: splash ? 4 : 7, child: const ChargeHero()),
            if (!splash) ...[
              const SizedBox(height: 22),
              Text(
                tr(context, 'Find. Reserve. Charge.', 'ابحث. احجز. اشحن.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 8, 32, 14),
                child: Text(
                  tr(
                    context,
                    'Locate nearby stations, reserve a charger, and power your journey with ChargeSpot.',
                    'اعثر على أقرب محطات الشحن، احجز شاحنك، وانطلق برحلتك مع ChargeSpot.',
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(20),
              child: ChargeButton(
                splash ? tr(context, 'Continue', 'متابعة') : tr(context, 'Get Started', 'ابدأ الآن'),
                () => setState(() => page++),
                icon: Icons.arrow_forward,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
