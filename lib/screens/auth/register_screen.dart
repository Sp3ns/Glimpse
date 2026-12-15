import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/username_rules.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/username_field.dart';
import 'auth_widgets.dart';

/// Single-page registration: identity, IGN and password together.
/// The IGN is availability-checked live; the profile transaction makes the final check.
/// Firebase then emails a verification link (see VerifyEmailScreen).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  bool _loading = false, _hide = true;
  String? _error;
  UsernameStatus _usernameStatus = UsernameStatus.idle;

  @override
  void dispose() {
    for (final c in [_name, _username, _email, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (_loading) return;
    if (!_form.currentState!.validate()) return;
    if (_usernameStatus == UsernameStatus.taken) {
      setState(() => _error = 'That username is already taken. Please choose another.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await context.read<AuthProvider>().register(
          displayName: _name.text.trim(),
          username: normalizeUsernameInput(_username.text),
          email: _email.text.trim().toLowerCase(),
          password: _pw.text,
        );
    if (!mounted) return;
    if (res.ok) {
      // The auth gate swaps the root (email verification, then interests); drop this pushed route.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      setState(() {
        _loading = false;
        _error = res.error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    return AuthShell(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Pick a name, your unique IGN and a password. You can change your IGN later.',
      footer: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('Already have an account?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        TextButton(onPressed: _loading ? null : () => Navigator.of(context).maybePop(), child: const Text('Log in')),
      ]),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) AuthErrorBanner(_error!),
          TextFormField(
            controller: _name,
            enabled: !_loading,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Display name', prefixIcon: Icon(Icons.badge_outlined)),
            validator: Validators.displayName,
          ),
          const SizedBox(height: 14),
          UsernameField(
            controller: _username,
            enabled: !_loading,
            isAvailable: auth.isUsernameAvailable,
            onStatusChanged: (s) {
              if (mounted) setState(() => _usernameStatus = s);
            },
            onSubmitted: _create,
            helperText: 'This is your IGN. It is unique and can be changed every 14 days.',
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            enabled: !_loading,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: Validators.email,
          ),
          const SizedBox(height: 14),
          PasswordField(
            controller: _pw,
            enabled: !_loading,
            visible: _hide,
            onToggle: () => setState(() => _hide = !_hide),
            helperText: 'At least 8 characters, with letters and numbers',
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            validator: Validators.password,
          ),
          const SizedBox(height: 14),
          PasswordField(
            controller: _pw2,
            enabled: !_loading,
            label: 'Confirm password',
            visible: _hide,
            onToggle: () => setState(() => _hide = !_hide),
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            onSubmitted: _create,
            validator: (v) => v != _pw.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _loading ? null : _create,
            child: _loading
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('Create account'),
          ),
          const SizedBox(height: 20),
          const OrDivider(),
          const SizedBox(height: 20),
          GoogleSignInButton(enabled: !_loading),
        ]),
      ),
    );
  }
}
