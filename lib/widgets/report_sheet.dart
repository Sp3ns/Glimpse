import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/moderation.dart';
import '../models/app_user.dart';
import '../models/post.dart';
import '../providers/auth_provider.dart';
import '../repositories/moderation_repository.dart';
import 'common.dart';

/// Opens the report dialog for a post or an account, then confirms with a snackbar.
Future<void> showReportSheet(BuildContext context, {Post? post, AppUser? user}) async {
  assert(post != null || user != null, 'Report a post or a user');
  final result = await showModalBottomSheet<_ReportResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(post: post, user: user),
  );
  if (result == null || !context.mounted) return;
  switch (result) {
    case _ReportResult.sent:
      showSnack(context, 'Thanks for reporting. Our team will review it.');
    case _ReportResult.duplicate:
      showSnack(context, 'You already reported this. Our team has it.');
    case _ReportResult.failed:
      showSnack(context, 'Could not send the report. Check your connection and try again.', error: true);
  }
}

enum _ReportResult { sent, duplicate, failed }

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({this.post, this.user});
  final Post? post;
  final AppUser? user;
  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _details = TextEditingController();
  String? _reason;
  bool _reasonError = false, _sending = false;

  bool get _isPost => widget.post != null;
  List<ReportReason> get _reasons => _isPost ? kPostReportReasons : kUserReportReasons;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_reason == null) {
      setState(() => _reasonError = true);
      return;
    }
    final me = context.read<AuthProvider>().profile;
    if (me == null) {
      Navigator.pop(context, _ReportResult.failed);
      return;
    }
    setState(() => _sending = true);
    try {
      await context.read<ModerationRepository>().report(
            reporterId: me.uid,
            type: _isPost ? 'post' : 'user',
            targetId: _isPost ? widget.post!.id : widget.user!.uid,
            targetOwnerId: _isPost ? widget.post!.ownerId : widget.user!.uid,
            reason: _reason!,
            details: _details.text,
          );
      if (mounted) Navigator.pop(context, _ReportResult.sent);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      // The report id is deterministic: a second report of the same target is a "denied update".
      Navigator.pop(context, e.code == 'permission-denied' ? _ReportResult.duplicate : _ReportResult.failed);
    } catch (_) {
      if (mounted) Navigator.pop(context, _ReportResult.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final target = _isPost ? '"${widget.post!.title}"' : '@${widget.user!.username}';
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: t.colorScheme.errorContainer, shape: BoxShape.circle),
                child: Icon(Icons.flag_outlined, color: t.colorScheme.error),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_isPost ? 'Report this post' : 'Report this account',
                      style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  Text(target, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ]),
            const SizedBox(height: 8),
            Text('Why are you reporting it?',
                style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            if (_reasonError)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Choose a reason first', style: TextStyle(color: t.colorScheme.error, fontSize: 12)),
              ),
            const SizedBox(height: 4),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) {
                if (_sending) return;
                setState(() {
                  _reason = v;
                  _reasonError = false;
                });
              },
              child: Column(children: [
                for (final r in _reasons)
                  RadioListTile<String>(
                    value: r.id,
                    contentPadding: EdgeInsets.zero,
                    dense: r.description.isEmpty,
                    title: Text(r.label),
                    subtitle: r.description.isEmpty ? null : Text(r.description),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _details,
              enabled: !_sending,
              maxLength: 300,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Add details (optional)', alignLabelWithHint: true),
            ),
            Text('Reports are private. The person you report is not told who reported them.',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: t.colorScheme.error, foregroundColor: t.colorScheme.onError),
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
                  : const Icon(Icons.send_outlined, size: 18),
              label: const Text('Submit report'),
            ),
            TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: const Text('Cancel')),
          ]),
        ),
      ),
    );
  }
}
