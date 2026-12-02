import 'package:flutter/material.dart';

/// Prompts for a single text value (collection name). Validation happens before the dialog closes.
Future<String?> promptForName(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
  required String? Function(String?) validator,
}) {
  final ctrl = TextEditingController(text: initial);
  final key = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Form(
        key: key,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Collection name'),
          validator: validator,
          onFieldSubmitted: (_) {
            if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
          onPressed: () {
            if (key.currentState!.validate()) Navigator.pop(ctx, ctrl.text.trim());
          },
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(100, 44),
            backgroundColor: destructive ? Theme.of(ctx).colorScheme.error : null,
            foregroundColor: destructive ? Theme.of(ctx).colorScheme.onError : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}
