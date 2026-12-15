import 'dart:async';
import 'package:flutter/material.dart';
import '../core/utils/username_rules.dart';
import '../core/utils/validators.dart';

enum UsernameStatus { idle, checking, available, taken, locked }

/// Username (IGN) input with live format + availability feedback.
///
/// Used at sign-up and when changing the IGN. When [cooldownUntil] is in the future the
/// field is locked and shows the remaining time (the 14-day rule is also enforced by
/// firestore.rules). The parent can listen to [onStatusChanged] to disable its submit
/// button while a name is taken or being checked.
class UsernameField extends StatefulWidget {
  const UsernameField({
    super.key,
    required this.controller,
    required this.isAvailable,
    this.currentUsername,
    this.cooldownUntil,
    this.enabled = true,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.onStatusChanged,
    this.labelText = 'Username / IGN',
    this.helperText,
  });

  final TextEditingController controller;
  final Future<bool> Function(String username) isAvailable;
  final String? currentUsername;
  final DateTime? cooldownUntil;
  final bool enabled;
  final TextInputAction textInputAction;
  final VoidCallback? onSubmitted;
  final ValueChanged<UsernameStatus>? onStatusChanged;
  final String labelText;
  final String? helperText;

  @override
  State<UsernameField> createState() => _UsernameFieldState();
}

class _UsernameFieldState extends State<UsernameField> {
  Timer? _debounce;
  UsernameStatus _status = UsernameStatus.idle;
  int _seq = 0; // ignores answers for old input

  bool get _coolingDown => widget.cooldownUntil != null && widget.cooldownUntil!.isAfter(DateTime.now());

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _evaluate(notify: false);
    });
  }

  @override
  void didUpdateWidget(covariant UsernameField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onChanged);
      widget.controller.addListener(_onChanged);
    }
    if (old.currentUsername != widget.currentUsername || old.cooldownUntil != widget.cooldownUntil) {
      _evaluate(notify: false);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _setStatus(UsernameStatus s, {bool notify = true}) {
    if (_status == s) return;
    _status = s;
    if (!notify) return;
    if (mounted) setState(() {});
    widget.onStatusChanged?.call(s);
  }

  void _onChanged() => _evaluate();

  void _evaluate({bool notify = true}) {
    _debounce?.cancel();
    if (_coolingDown) {
      _setStatus(UsernameStatus.locked, notify: notify);
      return;
    }
    final raw = normalizeUsernameInput(widget.controller.text);
    final formatError = Validators.username(raw);
    final unchanged = widget.currentUsername != null &&
        raw.isNotEmpty &&
        raw.toLowerCase() == widget.currentUsername!.toLowerCase();
    if (formatError != null) {
      _setStatus(UsernameStatus.idle, notify: notify);
      return;
    }
    if (unchanged) {
      _setStatus(UsernameStatus.available, notify: notify); // your own current name is fine
      return;
    }
    _setStatus(UsernameStatus.checking, notify: notify);
    final seq = ++_seq;
    _debounce = Timer(const Duration(milliseconds: 450), () => _check(raw, seq));
  }

  Future<void> _check(String name, int seq) async {
    bool free;
    try {
      free = await widget.isAvailable(name);
    } catch (_) {
      free = false;
    }
    if (!mounted || seq != _seq) return;
    if (normalizeUsernameInput(widget.controller.text).toLowerCase() != name.toLowerCase()) return;
    _setStatus(free ? UsernameStatus.available : UsernameStatus.taken);
  }

  Widget? _suffix(ThemeData t) {
    switch (_status) {
      case UsernameStatus.checking:
        return const Padding(padding: EdgeInsets.all(14), child: SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2)));
      case UsernameStatus.available:
        return Icon(Icons.check_circle_outline, color: t.colorScheme.primary);
      case UsernameStatus.taken:
        return Icon(Icons.error_outline, color: t.colorScheme.error);
      case UsernameStatus.locked:
        return Icon(Icons.lock_clock_outlined, color: t.colorScheme.onSurfaceVariant);
      case UsernameStatus.idle:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final locked = _coolingDown;
    final helper = locked
        ? 'You can change your username again in ${formatUsernameCooldown(widget.cooldownUntil!.difference(DateTime.now()))}.'
        : switch (_status) {
            UsernameStatus.checking => 'Checking availability...',
            UsernameStatus.available => 'Available',
            UsernameStatus.taken => 'That username is already taken',
            _ => widget.helperText ?? '3-20 characters: letters, numbers, _ or .',
          };
    final helperColor = switch (_status) {
      UsernameStatus.taken => t.colorScheme.error,
      UsernameStatus.available => t.colorScheme.primary,
      _ => t.colorScheme.onSurfaceVariant,
    };
    return Semantics(
      label: helper,
      child: TextFormField(
        controller: widget.controller,
        enabled: widget.enabled && !locked,
        autocorrect: false,
        textInputAction: widget.textInputAction,
        onFieldSubmitted: (_) => widget.onSubmitted?.call(),
        decoration: InputDecoration(
          labelText: widget.labelText,
          prefixText: '@',
          prefixIcon: const Icon(Icons.alternate_email),
          suffixIcon: _suffix(t),
          helperText: helper,
          helperMaxLines: 2,
          helperStyle: TextStyle(color: helperColor),
        ),
        validator: (v) => Validators.username(normalizeUsernameInput(v ?? '')),
      ),
    );
  }
}
