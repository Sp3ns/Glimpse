import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/glimpse_logo.dart';
import 'auth_widgets.dart';

/// Shown once to first-time Google users: pick a unique username (and confirm the display name).
/// The profile and the unique username are created in one transaction; afterwards the app continues to interest selection.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});
  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

enum _Avail { idle, checking, available, taken }

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  Timer? _debounce;
  _Avail _avail = _Avail.idle;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _name.text = auth.firebaseUser?.displayName ?? '';
    final suggestion = suggestUsername(auth.email ?? auth.firebaseUser?.displayName ?? '');
    _username.text = suggestion;
    if (Validators.username(suggestion) == null) _check(suggestion);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final u = v.trim().replaceFirst(RegExp(r'^@'), '');
    if (Validators.username(u) != null) {
      setState(() => _avail = _Avail.idle);
      return;
    }
    setState(() => _avail = _Avail.checking);
    _debounce = Timer(const Duration(milliseconds: 450), () => _check(u));
  }

  Future<void> _check(String u) async {
    final free = await context.read<AuthProvider>().isUsernameAvailable(u);
    if (!mounted || _username.text.trim().replaceFirst(RegExp(r'^@'), '') != u) return; // a newer value is being checked
    setState(() => _avail = free ? _Avail.available : _Avail.taken);
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_avail == _Avail.taken) {
      setState(() => _error = 'That username is already taken. Please choose another.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await context.read<AuthProvider>().completeProfile(
          username: _username.text.trim().replaceFirst(RegExp(r'^@'), ''),
          displayName: _name.text,
        );
    if (!mounted) return;
    // On success the auth gate replaces this screen automatically.
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
        if (err.toLowerCase().contains('taken')) _avail = _Avail.taken;
      });
    }
  }

  Widget? _suffix(ThemeData t) {
    switch (_avail) {
      case _Avail.checking:
        return const Padding(padding: EdgeInsets.all(14), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)));
      case _Avail.available:
        return Icon(Icons.check_circle_outline, color: t.colorScheme.primary);
      case _Avail.taken:
        return Icon(Icons.error_outline, color: t.colorScheme.error);
      case _Avail.idle:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final auth = context.read<AuthProvider>();
    final helper = switch (_avail) {
      _Avail.checking => 'Checking availability...',
      _Avail.available => 'Available',
      _Avail.taken => 'Already taken',
      _Avail.idle => 'Unique. Letters, numbers, _ and . only. Cannot be changed later.',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: GlimpseLogo(size: 52, showWordmark: true)),
                  const SizedBox(height: 24),
                  Text('Complete your profile', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Signed in as ${auth.email ?? 'your Google account'}. Choose how you appear on Glimpse.',
                    style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) AuthErrorBanner(_error!),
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
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onChanged: _onChanged,
                    onFieldSubmitted: (_) => _saving ? null : _submit(),
                    decoration: InputDecoration(
                      labelText: 'Username / IGN',
                      prefixText: '@',
                      helperText: helper,
                      helperMaxLines: 2,
                      prefixIcon: const Icon(Icons.alternate_email),
                      suffixIcon: _suffix(t),
                    ),
                    validator: (v) => Validators.username((v ?? '').replaceFirst(RegExp(r'^@'), '')),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _submit,
                    child: _saving
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Continue'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _saving ? null : auth.signOut, child: const Text('Use a different account')),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Turns an e-mail address or name into a valid username suggestion (3-20 chars of a-z, 0-9, _ and .).
String suggestUsername(String source) {
  var base = source.split('@').first.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_.]'), '_');
  if (base.length > 20) base = base.substring(0, 20);
  while (base.length < 3) {
    base += '_';
  }
  return base;
}
