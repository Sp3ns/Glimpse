import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/glimpse_logo.dart';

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
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 18),
        decoration: BoxDecoration(
          color: t.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.colorScheme.error.withValues(alpha: 0.25)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.error_outline, size: 20, color: t.colorScheme.error),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: TextStyle(color: t.colorScheme.onErrorContainer))),
        ]),
      ),
    );
  }
}

/// Shared frame for the login and registration pages: a soft branded backdrop,
/// a marketing panel on wide screens and a single, roomy form card.
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
    this.showBack = false,
  });
  final String title, subtitle;
  final Widget child;
  final Widget? footer;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 920;
    final card = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(wide ? 32 : 22, showBack ? 12 : 26, wide ? 32 : 22, 28),
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white),
        boxShadow: [
          BoxShadow(color: AppColors.midnight.withValues(alpha: 0.07), blurRadius: 44, offset: const Offset(0, 18)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (showBack)
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          ),
        if (!wide) ...[
          const Center(child: GlimpseLogo(size: 46, showWordmark: true)),
          const SizedBox(height: 22),
        ],
        Text(title, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        const SizedBox(height: 6),
        Text(subtitle, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant, height: 1.4)),
        const SizedBox(height: 24),
        child,
        if (footer != null) ...[const SizedBox(height: 18), footer!],
      ]),
    );
    return Scaffold(
      backgroundColor: AppColors.softGray,
      body: Stack(children: [
        const Positioned.fill(child: _AuthBackdrop()),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 18, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1040 : 460),
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                        const Expanded(child: _BrandPanel()),
                        const SizedBox(width: 48),
                        Expanded(child: card),
                      ])
                    : card,
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.royalBlue, Color(0xFF3A4A93), AppColors.midnight],
        ),
        boxShadow: [BoxShadow(color: AppColors.royalBlue.withValues(alpha: 0.25), blurRadius: 40, offset: const Offset(0, 20))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const GlimpseLogo(size: 52, showWordmark: true, onDark: true),
        const SizedBox(height: 36),
        Text('A world worth\nlooking at.',
            style: t.textTheme.displaySmall?.copyWith(color: AppColors.white, fontWeight: FontWeight.w800, height: 1.08, letterSpacing: -1)),
        const SizedBox(height: 14),
        Text('Discover inspiring images, follow creators you love and keep everything that catches your eye.',
            style: t.textTheme.bodyLarge?.copyWith(color: AppColors.white.withValues(alpha: 0.82), height: 1.45)),
        const SizedBox(height: 32),
        const _Feature(icon: Icons.explore_outlined, text: 'Explore a personalized feed'),
        const _Feature(icon: Icons.bookmark_border_rounded, text: 'Save into collections'),
        const _Feature(icon: Icons.people_outline_rounded, text: 'Follow and share creators'),
      ]),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: AppColors.white),
          ),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop();
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFEDF1FC), Color(0xFFF7F8FC), Colors.white],
                ),
              ),
            ),
          ),
          Positioned(top: -90, right: -70, child: _Blob(size: 280, color: AppColors.royalBlue.withValues(alpha: 0.10))),
          Positioned(bottom: -110, left: -90, child: _Blob(size: 340, color: AppColors.royalBlue.withValues(alpha: 0.07))),
        ]),
      );
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color));
}

/// Password input with the show/hide toggle shared by login and registration.
class PasswordField extends StatelessWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.visible,
    required this.onToggle,
    this.label = 'Password',
    this.helperText,
    this.validator,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.enabled = true,
  });

  final TextEditingController controller;
  final bool visible;
  final VoidCallback onToggle;
  final String label;
  final String? helperText;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final VoidCallback? onSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        enabled: enabled,
        obscureText: !visible,
        textInputAction: textInputAction,
        autofillHints: autofillHints,
        onFieldSubmitted: (_) => onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 2,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: visible ? 'Hide password' : 'Show password',
            icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: onToggle,
          ),
        ),
        validator: validator,
      );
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
