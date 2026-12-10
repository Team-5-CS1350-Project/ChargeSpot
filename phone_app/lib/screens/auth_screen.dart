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
          notifyUser(context, 'Check your email to confirm your account.');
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
      return notifyUser(context, 'Enter your email address first.');
    }
    setState(() => busy = true);
    try {
      await service.sendPasswordReset(addr);
      if (mounted) notifyUser(context, 'Check your inbox for the password reset link.');
    } catch (e) {
      if (mounted) notifyUser(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _field(TextEditingController c, String label, IconData icon, {bool secret = false, bool isEmail = false, bool isPhone = false, bool optional = false, String? Function(String)? check}) => Padding(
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
                tooltip: hidden ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              )
            : null,
      ),
      validator: (v) {
        final text = v ?? '';
        if (optional && text.trim().isEmpty) return null;
        return check?.call(text) ?? (text.trim().isEmpty ? 'Required' : null);
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.recovering && page < 2) return _intro();
    final register = page == 3 && !widget.recovering, recovery = widget.recovering;
    return Scaffold(
      appBar: register ? AppBar(leading: BackButton(onPressed: busy ? null : () => setState(() => page = 2))) : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(26), children: [
              if (!register) ...[const Brand(), const SizedBox(height: 32)],
              Text(
                recovery ? 'Reset Password' : (register ? 'Create Account' : 'Welcome Back'),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
              ),
              Text(recovery ? 'Enter your new password.' : (register ? 'Join ChargeSpot and start charging your EV easily.' : 'Sign in to your account')),
              const SizedBox(height: 24),
              Form(
                key: form,
                child: Column(children: [
                  if (register) ...[
                    _field(name, 'Full Name', Icons.person_outline),
                    _field(phone, 'Phone (optional)', Icons.phone_outlined, isPhone: true, optional: true),
                  ],
                  if (!recovery)
                    _field(
                      email,
                      'Email',
                      Icons.mail_outline,
                      isEmail: true,
                      check: (v) => RegExp(r'^[^ @]+@[^ @]+\.[^ @]+$').hasMatch(v.trim()) ? null : 'Enter a valid email',
                    ),
                  _field(
                    password,
                    'Password',
                    Icons.lock_outline,
                    secret: true,
                    check: (v) => (register || recovery) && v.length < 6 ? 'Use at least 6 characters' : null,
                  ),
                  if (register || recovery)
                    _field(
                      confirmation,
                      'Confirm Password',
                      Icons.lock_outline,
                      secret: true,
                      check: (v) => v == password.text ? null : 'Passwords do not match',
                    ),
                ]),
              ),
              if (!register && !recovery)
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: busy ? null : _reset, child: const Text('Forgot Password?'))),
              ChargeButton(
                busy ? 'Please wait…' : (recovery ? 'Update Password' : (register ? 'Sign Up' : 'Sign In')),
                busy ? null : _submit,
              ),
              if (!register && !recovery) ...[
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: busy ? null : () { confirmation.clear(); setState(() => page = 3); },
                    child: const Text('Don’t have an account?  Sign Up'),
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
            if (!splash) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () => setState(() => page = 2), child: const Text('Skip'))),
            if (splash) ...[
              const Spacer(),
              const Brand(light: true),
              const Center(child: Text('E V   C H A R G I N G   P L A T F O R M', style: TextStyle(color: Colors.white, fontSize: 11))),
              const Spacer(),
            ],
            Expanded(flex: splash ? 4 : 7, child: const ChargeHero()),
            if (!splash) ...[
              const SizedBox(height: 22),
              const Text('Find. Reserve. Charge.', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900)),
              const Padding(
                padding: EdgeInsets.fromLTRB(32, 8, 32, 14),
                child: Text('Locate nearby stations, reserve a charger, and power your journey with ChargeSpot.', textAlign: TextAlign.center),
              ),
            ],
            Padding(
              padding: const EdgeInsets.all(20),
              child: ChargeButton(splash ? 'Continue' : 'Get Started', () => setState(() => page++), icon: Icons.arrow_forward),
            ),
          ]),
        ),
      ),
    );
  }
}
