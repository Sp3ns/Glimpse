import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import 'auth_widgets.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _id = TextEditingController(); // email
  final _pw = TextEditingController();
  final _pwFocus = FocusNode();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    _pwFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final err = await context.read<AuthProvider>().signIn(_id.text.trim(), _pw.text);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = err;
    });
  }

  Future<void> _forgot() async {
    final ctrl = TextEditingController(text: _id.text.contains('@') ? _id.text.trim() : '');
    final email = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String? error;
        var busy = false;
        return StatefulBuilder(
          builder: (ctx, setState) => AlertDialog(
            icon: const Icon(Icons.lock_reset_rounded),
            title: const Text('Reset your password'),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Enter the email of your account and we will send you a reset link.'),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: 'Email', errorText: error, prefixIcon: const Icon(Icons.mail_outline)),
              ),
            ]),
            actions: [
              TextButton(onPressed: busy ? null : () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
                onPressed: busy
                    ? null
                    : () async {
                        final value = ctrl.text.trim();
                        final invalid = Validators.email(value);
                        if (invalid != null) {
                          setState(() => error = invalid);
                          return;
                        }
                        setState(() {
                          busy = true;
                          error = null;
                        });
                        final err = await context.read<AuthProvider>().resetPassword(value);
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setState(() {
                            busy = false;
                            error = err;
                          });
                          return;
                        }
                        Navigator.pop(ctx, value);
                      },
                child: busy
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                    : const Text('Send link'),
              ),
            ],
          ),
        );
      },
    );
    if (email == null || !mounted) return;
    showSnack(context, 'If an account exists for $email, a reset link is on its way.');
  }

  void _openRegister() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AuthShell(
      title: 'Welcome back',
      subtitle: 'Sign in to keep discovering, saving and sharing.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('New to Glimpse?', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
          TextButton(onPressed: _loading ? null : _openRegister, child: const Text('Create an account')),
        ],
      ),
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) AuthErrorBanner(_error!),
            TextFormField(
              controller: _id,
              enabled: !_loading,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              autofillHints: const [AutofillHints.username, AutofillHints.email],
              onFieldSubmitted: (_) => _pwFocus.requestFocus(),
              decoration: const InputDecoration(labelText: 'Email', hintText: 'you@example.com', prefixIcon: Icon(Icons.mail_outline)),
              validator: Validators.email,
            ),
            const SizedBox(height: 14),
            PasswordField(
              controller: _pw,
              enabled: !_loading,
              focusNode: _pwFocus,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              onSubmitted: _submit,
              validator: (v) => Validators.required(v, 'Password'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: _loading ? null : _forgot, child: const Text('Forgot password?')),
            ),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Log in'),
            ),
            const SizedBox(height: AppSpacing.lg),
            const OrDivider(),
            const SizedBox(height: AppSpacing.lg),
            GoogleSignInButton(enabled: !_loading),
          ]),
        ),
      ),
    );
  }
}
