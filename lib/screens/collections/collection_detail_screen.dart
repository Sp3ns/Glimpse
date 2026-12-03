import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';
import '../../models/collection.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../providers/collections_provider.dart';
import '../../repositories/collection_repository.dart';
import '../../repositories/post_repository.dart';
import '../../services/share_service.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/post_widgets.dart';
import 'collections_screen.dart';

class _Entry {
  _Entry(this.postId, this.post);
  final String postId;
  final Post? post; // null => original deleted or no longer visible
}

class CollectionDetailScreen extends StatefulWidget {
  const CollectionDetailScreen({super.key, required this.collectionId});
  final String collectionId;
  @override
  State<CollectionDetailScreen> createState() => _CollectionDetailScreenState();
}

class _CollectionDetailScreenState extends State<CollectionDetailScreen> {
  StreamSubscription<List<CollectionItem>>? _sub;
  List<_Entry> _entries = [];
  bool _loading = true;
  String? _error;
  final Map<String, Post?> _cache = {}; // postId -> post (null = deleted or not visible)
  int _seq = 0; // ignore answers from superseded snapshots

  @override
  void initState() {
    super.initState();
    final uid = context.read<AuthProvider>().profile!.uid;
    final repo = context.read<CollectionRepository>();
    final posts = context.read<PostRepository>();
    _sub = repo.watchItems(uid, widget.collectionId).listen((items) async {
      final seq = ++_seq;
      try {
        // Only fetch posts we have not loaded yet (saves reads on every snapshot).
        final missing = items.where((i) => !_cache.containsKey(i.postId)).toList();
        final fetched = await Future.wait(missing.map((i) async => MapEntry(i.postId, await posts.getPost(i.postId))));
        if (!mounted || seq != _seq) return;
        for (final e in fetched) {
          _cache[e.key] = e.value;
        }
        final list = [for (final i in items) _Entry(i.postId, _cache[i.postId])];
        setState(() {
          _entries = list;
          _loading = false;
          _error = null;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Could not load this collection.';
        });
      }
    }, onError: (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this collection.';
      });
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _remove(_Entry e) async {
    final me = context.read<AuthProvider>().profile!;
    try {
      await context.read<CollectionRepository>().removeFromCollection(
          me: me, postId: e.postId, cid: widget.collectionId, post: e.post);
      if (mounted) showSnack(context, 'Removed from collection');
    } catch (_) {
      if (mounted) showSnack(context, 'Could not remove it. Try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = context.watch<CollectionsProvider>();
    final matches = cp.collections.where((c) => c.id == widget.collectionId);
    if (matches.isEmpty && !cp.loading) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.folder_off_outlined, title: 'Collection not found'));
    }
    final col = matches.isEmpty ? null : matches.first;
    final shareable = _entries.map((e) => e.post).whereType<Post>().toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(col?.name ?? 'Collection', style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Share collection',
            icon: const Icon(Icons.share_outlined),
            onPressed: shareable.any((p) => p.isPublic) && col != null
                ? () => context.read<ShareService>().shareCollection(col.name, shareable)
                : null,
          ),
          if (col != null)
            PopupMenuButton<String>(
              tooltip: 'Collection options',
              onSelected: (v) async {
                if (v == 'rename') {
                  renameCollectionFlow(context, col);
                } else if (await deleteCollectionFlow(context, col) && context.mounted) {
                  Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'delete', child: Text('Delete collection')),
              ],
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!)
              : _entries.isEmpty
                  ? const EmptyState(
                      icon: Icons.bookmark_add_outlined,
                      title: 'This collection is empty',
                      message: 'Open any image and tap Save to add it here.',
                    )
                  : MasonryGridView.count(
                      padding: const EdgeInsets.all(12),
                      crossAxisCount: gridColumns(context),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      itemCount: _entries.length,
                      itemBuilder: (c, i) {
                        final e = _entries[i];
                        if (e.post == null) return _UnavailableTile(onRemove: () => _remove(e));
                        return Stack(children: [
                          PostTile(post: e.post!),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: IconButton.filledTonal(
                              tooltip: 'Remove from collection',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.bookmark_remove_outlined, size: 20),
                              onPressed: () async {
                                final ok = await confirmDialog(c,
                                    title: 'Remove from collection?',
                                    message: '"${e.post!.title}" will be removed from this collection only.',
                                    confirmLabel: 'Remove');
                                if (ok) _remove(e);
                              },
                            ),
                          ),
                        ]);
                      },
                    ),
    );
  }
}

class _UnavailableTile extends StatelessWidget {
  const _UnavailableTile({required this.onRemove});
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: t.colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.hide_image_outlined, color: t.colorScheme.outline, size: 36),
        const SizedBox(height: 8),
        const Text('No longer available', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('The creator deleted or hid this image.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        TextButton(onPressed: onRemove, child: const Text('Remove')),
      ]),
    );
  }
}
