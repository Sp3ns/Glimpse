import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/helpers.dart';
import '../../providers/blocks_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/common.dart';
import 'notification_router.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final np = context.watch<NotificationsProvider>();
    final blocks = context.watch<BlocksProvider>();
    final items = np.items.where((n) => n.fromUid == null || !blocks.isHidden(n.fromUid!)).toList();
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton(onPressed: np.unreadCount == 0 ? null : np.markAllRead, child: const Text('Mark all read')),
        ],
      ),
      body: np.loading
          ? const LoadingView()
          : np.error != null
              ? ErrorView(message: np.error!)
              : items.isEmpty
                  ? const EmptyState(icon: Icons.notifications_none, title: 'All caught up', message: 'You will see new followers, saves of your images and account updates here.')
                  : ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (c, i) {
                        final n = items[i];
                        return Dismissible(
                          key: ValueKey(n.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: t.colorScheme.errorContainer,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            child: Icon(Icons.delete_outline, color: t.colorScheme.onErrorContainer),
                          ),
                          onDismissed: (_) => np.remove(n.id),
                          child: ListTile(
                            tileColor: n.read ? null : t.colorScheme.primaryContainer.withValues(alpha: 0.35),
                            leading: CircleAvatar(
                              backgroundColor: t.colorScheme.primaryContainer,
                              child: Icon(
                                n.type == 'save'
                                    ? Icons.bookmark
                                    : n.type == 'follow'
                                        ? Icons.person_add_alt_1
                                        : Icons.waving_hand_outlined,
                                color: t.colorScheme.onPrimaryContainer,
                              ),
                            ),
                            title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w500 : FontWeight.w800)),
                            subtitle: Text('${n.body}\n${timeAgo(n.createdAt)}'),
                            isThreeLine: true,
                            onTap: () {
                              np.markRead(n.id);
                              openNotificationTarget(type: n.type, postId: n.postId, fromUid: n.fromUid, navigator: Navigator.of(c));
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}
