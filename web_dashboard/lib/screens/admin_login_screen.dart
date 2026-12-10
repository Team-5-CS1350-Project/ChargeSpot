import 'package:material_ui/material_ui.dart';
import '../services/admin_auth_service.dart';
import 'ui_helpers.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key, this.onSignedIn, this.recovering = false});
  final VoidCallback? onSignedIn;
  final bool recovering;

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _service = AdminAuthService();
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  bool _busy = false, _obscure = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      if (widget.recovering) {
        await _service.updatePassword(_password.text);
        if (mounted) notifyUser(context, 'Password updated.');
      } else {
        await _service.signIn(_email.text, _password.text);
      }
      widget.onSignedIn?.call();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgotPassword() async {
    final ctrl = TextEditingController(text: _email.text.trim());
    final sent = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Admin Password'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Admin Email')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send Link')),
        ],
      ),
    );
    final addr = ctrl.text.trim();
    ctrl.dispose();
    if (sent != true || !mounted) return;
    if (!addr.contains('@')) return notifyUser(context, 'Enter a valid email address.');
    await runAction(context, () => _service.sendPasswordReset(addr), ok: 'Reset email sent to $addr.');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.electric_bolt_rounded, size: 46, color: kOrange),
                  Text('ChargeSpot Admin', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, color: kEspresso)),
                  Text(widget.recovering ? 'Set New Password' : 'SystemAdmin sign-in required', textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  if (!widget.recovering) ...[
                    TextFormField(
                      controller: _email,
                      enabled: !_busy,
                      decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                      validator: (v) => (v ?? '').contains('@') ? null : 'Enter a valid email',
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _password,
                    enabled: !_busy,
                    obscureText: _obscure,
                    onFieldSubmitted: (_) => _signIn(),
                    decoration: InputDecoration(
                      labelText: widget.recovering ? 'New Password' : 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ),
                    validator: (v) {
                      final req = validateRequired(v, 'Enter password');
                      if (req != null) return req;
                      return (widget.recovering && (v?.length ?? 0) < 6) ? 'Use at least 6 characters' : null;
                    },
                  ),
                  if (!widget.recovering)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: _busy ? null : _forgotPassword, child: const Text('Forgot Password?')),
                    ),
                  if (_error != null) Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(_error!, style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
                  ),
                  FilledButton(
                    onPressed: _busy ? null : _signIn,
                    child: Text(_busy ? 'Please wait...' : (widget.recovering ? 'Update Password' : 'Sign In')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
