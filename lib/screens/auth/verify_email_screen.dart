import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/glimpse_logo.dart';

/// Shown to email/password accounts until they open the verification link Firebase emailed them.
/// (Google accounts are already verified and never see this screen.)
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> with WidgetsBindingObserver {
  static const _cooldown = 30;
  int _resendLeft = 0;
  bool _checking = false, _sending = false;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  /// Coming back from the mail app: check automatically.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_checking) _check(silent: true);
  }

  Future<void> _check({bool silent = false}) async {
    setState(() {
      _checking = true;
      if (!silent) _error = null;
    });
    final ok = await context.read<AuthProvider>().refreshVerification();
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (!ok && !silent) _error = 'Your email is not verified yet. Open the link in the email, then tap this button again.';
    });
    // When verified, the auth gate swaps this screen for the next one automatically.
  }

  Future<void> _resend() async {
    setState(() {
      _sending = true;
      _error = null;
    });
    final err = await context.read<AuthProvider>().resendVerificationEmail();
    if (!mounted) return;
    setState(() {
      _sending = false;
      _error = err;
      if (err == null) _resendLeft = _cooldown;
    });
    if (err == null) {
      showSnack(context, 'Verification email sent. Check your inbox and spam folder.');
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          if (_resendLeft > 0) _resendLeft--;
          if (_resendLeft == 0) _tick?.cancel();
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Center(child: GlimpseLogo(size: 52, showWordmark: true)),
                const SizedBox(height: 28),
                Icon(Icons.mark_email_unread_outlined, size: 56, color: t.colorScheme.primary),
                const SizedBox(height: 16),
                Text('Verify your email', textAlign: TextAlign.center, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Text(
                  'We sent a verification link to ${auth.email ?? 'your email address'}. '
                  'Open it, then come back and tap the button below.',
                  textAlign: TextAlign.center,
                  style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 20),
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(color: t.colorScheme.errorContainer, borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(Icons.error_outline, color: t.colorScheme.error),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_error!, style: TextStyle(color: t.colorScheme.onErrorContainer))),
                    ]),
                  ),
                FilledButton(
                  onPressed: _checking ? null : () => _check(),
                  child: _checking
                      ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text("I've verified my email"),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: (_sending || _resendLeft > 0) ? null : _resend,
                  child: Text(_resendLeft > 0 ? 'Resend email in ${_resendLeft}s' : 'Resend email'),
                ),
                TextButton(onPressed: auth.signOut, child: const Text('Use a different account')),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
