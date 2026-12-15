import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/username_rules.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/username_field.dart';
import 'auth_widgets.dart';

/// Shown once to first-time Google users: pick a unique username (and confirm the display name).
/// The profile and the unique username are created in one transaction; afterwards the app continues to interest selection.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});
  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  UsernameStatus _usernameStatus = UsernameStatus.idle;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _name.text = auth.firebaseUser?.displayName ?? '';
    _username.text = suggestUsername(auth.email ?? auth.firebaseUser?.displayName ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) return;
    if (_usernameStatus == UsernameStatus.taken) {
      setState(() => _error = 'That username is already taken. Please choose another.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final err = await context.read<AuthProvider>().completeProfile(
          username: normalizeUsernameInput(_username.text),
          displayName: _name.text,
        );
    if (!mounted) return;
    // On success the auth gate replaces this screen automatically.
    if (err != null) {
      setState(() {
        _saving = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    return AuthShell(
      title: 'Complete your profile',
      subtitle: 'Signed in as ${auth.email ?? 'your Google account'}. Choose how you appear on Glimpse.',
      footer: TextButton(onPressed: _saving ? null : auth.signOut, child: const Text('Use a different account')),
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) AuthErrorBanner(_error!),
          TextFormField(
            controller: _name,
            enabled: !_saving,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Display name', prefixIcon: Icon(Icons.badge_outlined)),
            validator: Validators.displayName,
          ),
          const SizedBox(height: 14),
          UsernameField(
            controller: _username,
            enabled: !_saving,
            isAvailable: auth.isUsernameAvailable,
            onStatusChanged: (s) {
              if (mounted) setState(() => _usernameStatus = s);
            },
            onSubmitted: _submit,
            helperText: 'Unique. Letters, numbers, _ and . only. You can change it every 14 days.',
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('Continue'),
          ),
        ]),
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
