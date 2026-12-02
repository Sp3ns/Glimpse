import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/helpers.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/post_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/post_widgets.dart';
import 'edit_post_screen.dart';

class MyContentScreen extends StatelessWidget {
  const MyContentScreen({super.key});

  Future<void> _delete(BuildContext context, Post p) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete "${p.title}"?',
      message: 'This permanently deletes your image. People who saved it will see it as unavailable. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<PostRepository>().delete(p.id);
      if (context.mounted) showSnack(context, 'Post deleted');
    } catch (_) {
      if (context.mounted) showSnack(context, 'Could not delete the post. Try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().profile!.uid;
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My content', style: TextStyle(fontWeight: FontWeight.w800))),
      body: StreamBuilder<List<Post>>(
        stream: context.read<PostRepository>().watchOwn(uid),
        builder: (context, snap) {
          if (snap.hasError) return const ErrorView(message: 'Could not load your posts. Check your connection.');
          if (!snap.hasData) return const LoadingView();
          final posts = snap.data!;
          if (posts.isEmpty) {
            return const EmptyState(
              icon: Icons.add_photo_alternate_outlined,
              title: 'You have not uploaded anything yet',
              message: 'Use the Upload tab to share your first image.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: posts.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (c, i) {
              final p = posts[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openPost(c, p),
                  child: Row(children: [
                    SizedBox(
                      width: 96,
                      height: 96,
                      child: CachedNetworkImage(
                        imageUrl: p.thumb(300),
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const ImageUnavailable(),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('${p.category} • ${timeAgo(p.createdAt)}', style: t.textTheme.bodySmall),
                          const SizedBox(height: 6),
                          Row(children: [
                            Icon(p.isPublic ? Icons.public : Icons.lock_outline, size: 14, color: t.colorScheme.outline),
                            const SizedBox(width: 4),
                            Text(p.isPublic ? 'Public' : 'Private', style: t.textTheme.bodySmall),
                            const SizedBox(width: 12),
                            Icon(Icons.bookmark_outline, size: 14, color: t.colorScheme.outline),
                            const SizedBox(width: 2),
                            Text('${p.saveCount}', style: t.textTheme.bodySmall),
                          ]),
                        ]),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Post options',
                      onSelected: (v) => v == 'edit'
                          ? Navigator.of(c).push(MaterialPageRoute(builder: (_) => EditPostScreen(post: p)))
                          : _delete(c, p),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
