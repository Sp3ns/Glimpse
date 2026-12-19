import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/app_user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/blocks_provider.dart';
import '../../repositories/moderation_repository.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/common.dart';

/// The accounts the signed-in user blocked, with an Unblock action.
class BlockedAccountsScreen extends StatefulWidget {
  const BlockedAccountsScreen({super.key});
  @override
  State<BlockedAccountsScreen> createState() => _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState extends State<BlockedAccountsScreen> {
  final Map<String, Future<AppUser?>> _users = {};

  Future<void> _unblock(String uid) async {
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    try {
      await context.read<ModerationRepository>().unblock(me: me.uid, target: uid);
      if (mounted) showSnack(context, 'Account unblocked');
    } on ModerationFailure catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not unblock this account. Try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocks = context.watch<BlocksProvider>();
    final ids = blocks.blocked.toList()..sort();
    final users = context.read<UserRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked accounts', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ids.isEmpty
          ? const EmptyState(
              icon: Icons.block,
              title: 'Nobody is blocked',
              message: 'Accounts you block are hidden everywhere. They will appear here so you can unblock them.',
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: ids.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (c, i) {
                final uid = ids[i];
                final future = _users.putIfAbsent(uid, () => users.getUser(uid));
                return FutureBuilder<AppUser?>(
                  future: future,
                  builder: (c, snap) {
                    final u = snap.data;
                    return ListTile(
                      leading: UserAvatar(url: u?.photoUrl ?? '', name: u?.displayName ?? '?', radius: 22),
                      title: Text(u?.displayName ?? 'Account', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(u == null ? '@$uid' : '@${u.username}'),
                      trailing: OutlinedButton(onPressed: () => _unblock(uid), child: const Text('Unblock')),
                    );
                  },
                );
              },
            ),
    );
  }
}
