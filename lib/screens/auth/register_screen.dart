import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/glimpse_logo.dart';
import 'auth_widgets.dart';

enum _Step { details, password }

/// Registration in two steps: (1) display name, username/IGN and email, (2) password.
/// The account is created at the end; Firebase then emails a verification link, and the app asks the user to
/// confirm it before continuing (see VerifyEmailScreen).
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _detailsForm = GlobalKey<FormState>();
  final _pwForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  _Step _step = _Step.details;
  bool _loading = false, _hide = true;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _username, _email, _pw, _pw2]) {
      c.dispose();
    }
    super.dispose();
  }

  void _next() {
    if (!_detailsForm.currentState!.validate()) return;
    setState(() {
      _error = null;
      _step = _Step.password;
    });
  }

  Future<void> _create() async {
    if (!_pwForm.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await context.read<AuthProvider>().register(
          displayName: _name.text.trim(),
          username: _username.text.trim().replaceFirst(RegExp(r'^@'), ''),
          email: _email.text.trim().toLowerCase(),
          password: _pw.text,
        );
    if (!mounted) return;
    if (res.ok) {
      // The auth gate swaps the root (email verification, then interests); remove this pushed route.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } else {
      setState(() {
        _loading = false;
        _error = res.error;
        if (res.fixDetails) _step = _Step.details; // username/email problems are fixed on the first step
      });
    }
  }

  void _back() {
    if (_step == _Step.details) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _error = null;
      _pw.clear();
      _pw2.clear();
      _step = _Step.details;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final index = _step.index;
    return PopScope(
      canPop: _step == _Step.details,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Create account'), leading: BackButton(onPressed: () {
          if (!_loading) _back();
        })),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: GlimpseLogo(size: 52, showWordmark: true)),
                  const SizedBox(height: 20),
                  Semantics(
                    label: 'Step ${index + 1} of 2',
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Step ${index + 1} of 2', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 6),
                      ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: (index + 1) / 2, minHeight: 6)),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) AuthErrorBanner(_error!),
                  if (_step == _Step.details) _details(t),
                  if (_step == _Step.password) _passwordStep(t),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(ThemeData t) => Form(
        key: _detailsForm,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Tell us who you are', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Display name', prefixIcon: Icon(Icons.badge_outlined)),
            validator: Validators.displayName,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _username,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Username / IGN',
              prefixText: '@',
              helperText: 'Unique. Letters, numbers, _ and . only. Cannot be changed later.',
              helperMaxLines: 2,
              prefixIcon: Icon(Icons.alternate_email),
            ),
            validator: (v) => Validators.username((v ?? '').replaceFirst(RegExp(r'^@'), '')),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _next(),
            decoration: const InputDecoration(
              labelText: 'Email',
              helperText: 'We will email you a link to verify this address.',
              helperMaxLines: 2,
              prefixIcon: Icon(Icons.mail_outline),
            ),
            validator: Validators.email,
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _next, child: const Text('Continue')),
          const SizedBox(height: 16),
          const OrDivider(),
          const SizedBox(height: 16),
          GoogleSignInButton(enabled: !_loading),
        ]),
      );

  Widget _passwordStep(ThemeData t) => Form(
        key: _pwForm,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Icons.alternate_email, color: t.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('@${_username.text.trim().replaceFirst(RegExp(r'^@'), '')}  ·  ${_email.text.trim()}', style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 16),
          Text('Create your password', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _pw,
            obscureText: _hide,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: 'At least 8 characters, with letters and numbers',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                tooltip: _hide ? 'Show password' : 'Hide password',
                icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
            validator: Validators.password,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _pw2,
            obscureText: _hide,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _loading ? null : _create(),
            decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.lock_outline)),
            validator: (v) => v != _pw.text ? 'Passwords do not match' : null,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _create,
            child: _loading
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('Create account'),
          ),
        ]),
      );
}
