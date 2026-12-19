import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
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
  final _pw2Focus = FocusNode();

  bool _loading = false;
  String? _error;
  UsernameStatus _usernameStatus = UsernameStatus.idle;

  @override
  void initState() {
    super.initState();
    // Rebuild the strength hint as the password is typed.
    _pw.addListener(_onPasswordChanged);
  }

  void _onPasswordChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _pw.removeListener(_onPasswordChanged);
    for (final c in [_name, _username, _email, _pw, _pw2]) {
      c.dispose();
    }
    _pw2Focus.dispose();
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
    final t = Theme.of(context);
    return AuthShell(
      showBack: true,
      title: 'Create your account',
      subtitle: 'Pick a name, your unique IGN and a password. You can change your IGN later.',
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Already have an account?', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
          TextButton(onPressed: _loading ? null : () => Navigator.of(context).maybePop(), child: const Text('Log in')),
        ],
      ),
      child: AutofillGroup(
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) AuthErrorBanner(_error!),
            _SectionLabel(t, 'Your identity'),
            const SizedBox(height: 10),
            TextFormField(
              controller: _name,
              enabled: !_loading,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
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
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                hintText: 'you@example.com',
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: Validators.email,
            ),
            const SizedBox(height: AppSpacing.lg),
            _SectionLabel(t, 'Security'),
            const SizedBox(height: 10),
            PasswordField(
              controller: _pw,
              enabled: !_loading,
              helperText: 'At least 8 characters, with letters and numbers',
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: () => _pw2Focus.requestFocus(),
              validator: Validators.password,
            ),
            _PasswordStrength(password: _pw.text),
            const SizedBox(height: 14),
            PasswordField(
              controller: _pw2,
              enabled: !_loading,
              focusNode: _pw2Focus,
              label: 'Confirm password',
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: _create,
              validator: (v) => v != _pw.text ? 'Passwords do not match' : null,
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _loading ? null : _create,
              child: _loading
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Text('Create account'),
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.t, this.label);
  final ThemeData t;
  final String label;
  @override
  Widget build(BuildContext context) => Text(
        label.toUpperCase(),
        style: t.textTheme.labelMedium?.copyWith(
          color: t.colorScheme.primary,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.9,
        ),
      );
}

/// Quiet strength hint under the password: a bar plus a word, so the feedback
/// never relies on colour alone.
class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.password});
  final String password;

  int get _score {
    if (password.isEmpty) return 0;
    var s = 0;
    if (password.length >= 8) s++;
    if (password.length >= 12) s++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) && RegExp(r'\d').hasMatch(password)) s++;
    if (RegExp(r'[A-Z]').hasMatch(password) && RegExp(r'[a-z]').hasMatch(password)) s++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) s++;
    return s.clamp(0, 4);
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    final score = _score;
    final (label, color) = switch (score) {
      <= 1 => ('Weak password', t.colorScheme.error),
      2 => ('Fair password', AppColors.warning),
      3 => ('Good password', AppColors.success),
      _ => ('Strong password', AppColors.success),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 10, left: 4, right: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 4,
                decoration: BoxDecoration(
                  color: i < score ? color : t.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            if (i < 3) const SizedBox(width: 5),
          ],
        ]),
        const SizedBox(height: 6),
        Text(label, style: t.textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
