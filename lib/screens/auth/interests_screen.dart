import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';

/// Used for onboarding (after sign-up) and for editing interests from Settings.
class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key, this.editing = false});
  final bool editing;
  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  late final Set<String> _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = {...?context.read<AuthProvider>().profile?.interests};
  }

  Future<void> _save(List<String> list) async {
    setState(() => _saving = true);
    final err = await context.read<AuthProvider>().saveInterests(list);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) {
      showSnack(context, err, error: true);
    } else if (widget.editing) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Interests updated')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing ? 'Your interests' : 'Welcome'),
        automaticallyImplyLeading: widget.editing,
        actions: [
          if (!widget.editing) TextButton(onPressed: _saving ? null : () => _save([]), child: const Text('Skip')),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('What inspires you?', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('Pick a few topics. Recommended for You is built from your interests, what you save and what you view.',
                      style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 24),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final c in kCategories)
                      FilterChip(
                        avatar: Icon(c.icon, size: 18),
                        label: Text(c.name),
                        selected: _selected.contains(c.name),
                        onSelected: _saving ? null : (v) => setState(() => v ? _selected.add(c.name) : _selected.remove(c.name)),
                      ),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: (_selected.isEmpty && !widget.editing) || _saving ? null : () => _save(_selected.toList()),
                child: _saving
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Text(widget.editing ? 'Save' : 'Continue (${_selected.length} selected)'),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
