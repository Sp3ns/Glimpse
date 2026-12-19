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
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const Divider(indent: 72, endIndent: 16),
                      itemBuilder: (c, i) {
                        final n = items[i];
                        return Dismissible(
                          key: ValueKey(n.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            decoration: BoxDecoration(
                              color: t.colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            child: Icon(Icons.delete_outline, color: t.colorScheme.onErrorContainer),
                          ),
                          onDismissed: (_) => np.remove(n.id),
                          child: ListTile(
                            tileColor: n.read ? null : t.colorScheme.primaryContainer.withValues(alpha: 0.35),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: Badge(
                              isLabelVisible: !n.read,
                              smallSize: 8,
                              child: CircleAvatar(
                                radius: 22,
                                backgroundColor: t.colorScheme.primaryContainer,
                                child: Icon(
                                  n.type == 'save'
                                      ? Icons.bookmark
                                      : n.type == 'follow'
                                          ? Icons.person_add_alt_1
                                          : Icons.waving_hand_outlined,
                                  size: 20,
                                  color: t.colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w600 : FontWeight.w800)),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                                const SizedBox(height: 2),
                                Text(timeAgo(n.createdAt), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.outline)),
                              ]),
                            ),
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
