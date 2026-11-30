import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  int page = 0;
  bool hidden = true;
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> submit() async {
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
        );
        if (profile == null && mounted) {
          setState(() => page = 2);
          notifyUser(context, 'Check your email to confirm your account.');
        }
      } else {
        await service.signIn(email.text, password.text);
      }
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> reset() async {
    final address = email.text.trim();
    if (!RegExp(r'^[^ @]+@[^ @]+\.[^ @]+$').hasMatch(address)) {
      notifyUser(context, 'Enter your email address first.');
      return;
    }
    setState(() => busy = true);
    try {
      await service.sendPasswordReset(address);
      if (mounted) {
        notifyUser(context, 'Check your inbox for the password reset link.');
      }
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> social(OAuthProvider provider) async {
    setState(() => busy = true);
    try {
      await service.signInWithProvider(provider);
    } catch (error) {
      if (mounted) notifyUser(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool secret = false,
    bool isEmail = false,
    String? Function(String)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: !busy,
      obscureText: secret && hidden,
      keyboardType: isEmail ? TextInputType.emailAddress : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        suffixIcon: secret
            ? IconButton(
                tooltip: hidden ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => hidden = !hidden),
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
      validator: (value) =>
          check?.call(value ?? '') ??
          ((value ?? '').trim().isEmpty ? 'Required' : null),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.recovering && page < 2) return introduction();
    final register = page == 3 && !widget.recovering;
    final recovery = widget.recovering;
    return Scaffold(
      appBar: register
          ? AppBar(
              leading: BackButton(
                onPressed: busy ? null : () => setState(() => page = 2),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(26),
              children: [
                if (!register) ...[const Brand(), const SizedBox(height: 32)],
                Text(
                  recovery
                      ? 'Reset Password'
                      : register
                      ? 'Create Account'
                      : 'Welcome Back',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  recovery
                      ? 'Enter your new password.'
                      : register
                      ? 'Join ChargeSpot and start charging your EV easily.'
                      : 'Sign in to your account',
                ),
                const SizedBox(height: 24),
                Form(
                  key: form,
                  child: Column(
                    children: [
                      if (register)
                        field(name, 'Full Name', Icons.person_outline),
                      if (!recovery)
                        field(
                          email,
                          'Email',
                          Icons.mail_outline,
                          isEmail: true,
                          check: (value) =>
                              RegExp(
                                r'^[^ @]+@[^ @]+\.[^ @]+$',
                              ).hasMatch(value.trim())
                              ? null
                              : 'Enter a valid email',
                        ),
                      field(
                        password,
                        'Password',
                        Icons.lock_outline,
                        secret: true,
                        check: (value) =>
                            (register || recovery) && value.length < 6
                            ? 'Use at least 6 characters'
                            : null,
                      ),
                      if (register || recovery)
                        field(
                          confirmation,
                          'Confirm Password',
                          Icons.lock_outline,
                          secret: true,
                          check: (value) => value == password.text
                              ? null
                              : 'Passwords do not match',
                        ),
                    ],
                  ),
                ),
                if (!register && !recovery)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : reset,
                      child: const Text('Forgot Password?'),
                    ),
                  ),
                ChargeButton(
                  busy
                      ? 'Please wait…'
                      : recovery
                      ? 'Update Password'
                      : register
                      ? 'Sign Up'
                      : 'Sign In',
                  busy ? null : submit,
                ),
                if (!register && !recovery) ...[
                  const SizedBox(height: 16),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text('or continue with'),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => social(OAuthProvider.apple),
                          icon: const Icon(Icons.apple),
                          label: const Text('Apple'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () => social(OAuthProvider.google),
                          icon: const Text(
                            'G',
                            style: TextStyle(
                              color: Colors.blue,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          label: const Text('Google'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton(
                      onPressed: busy
                          ? null
                          : () {
                              confirmation.clear();
                              setState(() => page = 3);
                            },
                      child: const Text('Don’t have an account?  Sign Up'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget introduction() {
    final splash = page == 0;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: splash ? warmGradient : null),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!splash)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() => page = 2),
                    child: const Text('Skip'),
                  ),
                ),
              if (splash) ...[
                const Spacer(),
                const Brand(light: true),
                const Center(
                  child: Text(
                    'E V   C H A R G I N G   P L A T F O R M',
                    style: TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
                const Spacer(),
              ],
              Expanded(flex: splash ? 4 : 7, child: const ChargeHero()),
              if (!splash) ...[
                const SizedBox(height: 22),
                const Text(
                  'Find. Reserve. Charge.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(32, 8, 32, 14),
                  child: Text(
                    'Locate nearby stations, reserve a charger, and power your journey with ChargeSpot.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.all(20),
                child: ChargeButton(
                  splash ? 'Continue' : 'Get Started',
                  () => setState(() => page++),
                  icon: Icons.arrow_forward,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
