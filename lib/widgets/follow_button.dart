import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_keys.dart';
import '../models/app_user.dart';
import '../providers/auth_provider.dart';
import '../providers/blocks_provider.dart';
import '../providers/following_feed_provider.dart';
import '../repositories/follow_repository.dart';
import 'common.dart';
import 'dialogs.dart';

/// Follow / Following control. The follow state is read live from Firestore; a follow or unfollow writes
/// both sides of the relationship in one transaction (see FollowRepository).
class FollowButton extends StatefulWidget {
  const FollowButton({super.key, required this.target, this.compact = false});
  final AppUser target;
  final bool compact;

  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  bool _busy = false;
  Stream<bool>? _stream;

  @override
  void initState() {
    super.initState();
    _bind();
  }

  @override
  void didUpdateWidget(covariant FollowButton old) {
    super.didUpdateWidget(old);
    if (old.target.uid != widget.target.uid) _bind();
  }

  void _bind() {
    final me = context.read<AuthProvider>().profile;
    _stream = me == null ? null : context.read<FollowRepository>().watchIsFollowing(me.uid, widget.target.uid);
  }

  Future<void> _toggle(bool following) async {
    final t = widget.target;
    final me = context.read<AuthProvider>().profile;
    final repo = context.read<FollowRepository>();
    final feed = context.read<FollowingFeedProvider>();
    if (me == null) return;
    if (following) {
      final ok = await confirmDialog(
        context,
        title: 'Unfollow @${t.username}?',
        message: 'Their posts will no longer appear in your Following feed.',
        confirmLabel: 'Unfollow',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      if (following) {
        await repo.unfollow(me: me, target: t);
      } else {
        await repo.follow(me: me, target: t);
      }
      feed.refresh();
      if (!mounted) return;
      if (following) {
        showSnack(context, 'Unfollowed @${t.username}', actionLabel: 'Undo', onAction: () async {
          try {
            await repo.follow(me: me, target: t);
            feed.refresh();
          } on FirebaseException catch (e) {
            messengerKey.currentState?.showSnackBar(SnackBar(content: Text(_message(e))));
          }
        });
      } else {
        showSnack(context, 'You are now following @${t.username}');
      }
    } on FirebaseException catch (e) {
      if (mounted) showSnack(context, _message(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static String _message(FirebaseException e) => e.code == 'unavailable'
      ? 'No connection. Please try again.'
      : e.code == 'permission-denied'
          ? 'You cannot follow this account right now.'
          : 'Could not update. Please try again.';

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().profile;
    if (me == null || me.uid == widget.target.uid) return const SizedBox.shrink(); // never follow yourself
    if (context.watch<BlocksProvider>().isHidden(widget.target.uid)) return const SizedBox.shrink();
    final stream = _stream;
    final size = Size(widget.compact ? 112 : 160, widget.compact ? 44 : 48);
    return StreamBuilder<bool>(
      stream: stream,
      builder: (context, snap) {
        final following = snap.data ?? false;
        final waiting = !snap.hasData && !snap.hasError;
        final disabled = _busy || waiting;
        final spinner = const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2.2));
        if (following) {
          return OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: size),
            onPressed: disabled ? null : () => _toggle(true),
            icon: disabled ? spinner : const Icon(Icons.check, size: 18),
            label: const Text('Following'),
          );
        }
        return FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: size),
          onPressed: disabled ? null : () => _toggle(false),
          icon: disabled ? spinner : const Icon(Icons.person_add_alt_1, size: 18),
          label: const Text('Follow'),
        );
      },
    );
  }
}
