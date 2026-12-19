import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/glimpse_logo.dart';
import '../../widgets/google_logo.dart';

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
      padding: EdgeInsets.fromLTRB(wide ? 36 : 22, showBack ? 12 : 28, wide ? 36 : 22, 30),
      decoration: BoxDecoration(
        color: AppColors.deepNavy,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: t.colorScheme.outlineVariant.withValues(alpha: 0.7)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 48, offset: const Offset(0, 20)),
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
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(title, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        const SizedBox(height: 8),
        Text(subtitle, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant, height: 1.45)),
        const SizedBox(height: AppSpacing.lg),
        child,
        if (footer != null) ...[const SizedBox(height: AppSpacing.md), footer!],
      ]),
    );
    return Scaffold(
      backgroundColor: AppColors.midnightBlack,
      body: Stack(children: [
        const Positioned.fill(child: _AuthBackdrop()),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 18, vertical: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 1060 : 440),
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
        gradient: AppColors.panelGradient,
        boxShadow: [BoxShadow(color: AppColors.vibrantMagenta.withValues(alpha: 0.30), blurRadius: 40, offset: const Offset(0, 20))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        const GlimpseLogo(size: 52, showWordmark: true, onDark: true),
        const SizedBox(height: 36),
        Text('A world worth\nlooking at.',
            style: t.textTheme.displaySmall?.copyWith(color: AppColors.offWhite, fontWeight: FontWeight.w800, height: 1.08, letterSpacing: -1)),
        const SizedBox(height: 14),
        Text('Discover inspiring images, follow creators you love and keep everything that catches your eye.',
            style: t.textTheme.bodyLarge?.copyWith(color: AppColors.offWhite.withValues(alpha: 0.85), height: 1.45)),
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
            decoration: BoxDecoration(color: AppColors.offWhite.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: AppColors.offWhite),
          ),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(color: AppColors.offWhite, fontWeight: FontWeight.w600)),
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
                  colors: [AppColors.midnightBlack, AppColors.deepNavy, Color(0xFF1E1730)],
                ),
              ),
            ),
          ),
          Positioned(top: -90, right: -70, child: _Blob(size: 280, color: AppColors.vibrantMagenta.withValues(alpha: 0.12))),
          Positioned(bottom: -110, left: -90, child: _Blob(size: 340, color: AppColors.royalPurple.withValues(alpha: 0.14))),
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

/// Password input with its own show/hide toggle. Hidden by default: the text is
/// only revealed while the user presses the eye button, and each field keeps
/// its own state (the confirm field never reveals the first one).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.helperText,
    this.validator,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.enabled = true,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String? helperText;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final VoidCallback? onSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final FocusNode? focusNode;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false; // hidden by default

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: widget.controller,
        focusNode: widget.focusNode,
        enabled: widget.enabled,
        obscureText: !_visible,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: widget.textInputAction,
        autofillHints: widget.autofillHints,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helperText,
          helperMaxLines: 2,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            tooltip: _visible ? 'Hide password' : 'Show password',
            icon: Icon(_visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _visible = !_visible),
          ),
        ),
        validator: widget.validator,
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
    // Follows Google's sign-in branding: the official multicolored "G" mark at
    // its standard 18-20px size, here on the app's dark button surface.
    return OutlinedButton.icon(
      onPressed: (!widget.enabled || _busy) ? null : _run,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.darkPurple,
        foregroundColor: AppColors.offWhite,
        side: const BorderSide(color: AppColors.borderStrong),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      icon: _busy
          ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.2))
          : const GoogleLogo(size: 20),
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
