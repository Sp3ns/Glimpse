import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';

/// Inline, accessible error message used by every auth screen (icon + text, never colour alone).
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(color: t.colorScheme.errorContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.error_outline, color: t.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: t.colorScheme.onErrorContainer))),
        ]),
      ),
    );
  }
}

class OrDivider extends StatelessWidget {
  const OrDivider({super.key});
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(children: [
      const Expanded(child: Divider()),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text('or', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
      ),
      const Expanded(child: Divider()),
    ]);
  }
}

/// "Continue with Google" for both the login and the registration pages.
/// Handles cancellation, errors and linking to an existing email/password account.
class GoogleSignInButton extends StatefulWidget {
  const GoogleSignInButton({super.key, this.enabled = true});
  final bool enabled;
  @override
  State<GoogleSignInButton> createState() => _GoogleSignInButtonState();
}

class _GoogleSignInButtonState extends State<GoogleSignInButton> {
  bool _busy = false;

  Future<void> _run() async {
    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    final res = await auth.signInWithGoogle();
    if (!mounted) return;
    setState(() => _busy = false);
    switch (res.outcome) {
      case GoogleOutcome.signedIn:
        // The auth gate swaps the root (Complete profile, interests or home); drop any pushed route.
        Navigator.of(context).popUntil((r) => r.isFirst);
        break;
      case GoogleOutcome.cancelled:
        break; // the user closed the Google window: no error message needed
      case GoogleOutcome.needsLink:
        final linked = await showGoogleLinkDialog(context, email: res.email ?? '');
        if (linked == true && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        break;
      case GoogleOutcome.error:
        showSnack(context, res.message ?? 'Google sign-in failed.', error: true);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: (!widget.enabled || _busy) ? null : _run,
      icon: _busy
          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
          : const Icon(Icons.g_mobiledata_rounded, size: 30),
      label: const Text('Continue with Google'),
    );
  }
}

/// An account with this email already exists: verify its password, then link Google to it.
Future<bool?> showGoogleLinkDialog(BuildContext context, {required String email}) {
  final pw = TextEditingController();
  String? error;
  bool busy = false;
  bool hide = true;
  final auth = context.read<AuthProvider>();
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Link your Google account'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('A Glimpse account already exists for ${email.isEmpty ? 'this email' : email}. '
              'Enter its password once to link Google to it.'),
          const SizedBox(height: 16),
          TextField(
            controller: pw,
            obscureText: hide,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Glimpse password',
              errorText: error,
              suffixIcon: IconButton(
                tooltip: hide ? 'Show password' : 'Hide password',
                icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => hide = !hide),
              ),
            ),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: busy
                ? null
                : () {
                    auth.cancelPendingGoogleLink();
                    Navigator.pop(ctx, false);
                  },
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: busy
                ? null
                : () async {
                    if (pw.text.isEmpty) {
                      setState(() => error = 'Enter your password');
                      return;
                    }
                    setState(() {
                      busy = true;
                      error = null;
                    });
                    final err = await auth.linkPendingGoogle(email: email, password: pw.text);
                    if (!ctx.mounted) return;
                    if (err == null) {
                      Navigator.pop(ctx, true);
                    } else {
                      setState(() {
                        busy = false;
                        error = err;
                      });
                    }
                  },
            child: busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
                : const Text('Link account'),
          ),
        ],
      ),
    ),
  );
}
