import 'package:flutter/material.dart';
import '../../core/theme.dart';
import 'package:provider/provider.dart';
import '../../core/utils/helpers.dart';
import '../../models/app_user.dart';
import '../../models/collection.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../providers/blocks_provider.dart';
import '../../providers/following_feed_provider.dart';
import '../../repositories/activity_repository.dart';
import '../../repositories/collection_repository.dart';
import '../../repositories/moderation_repository.dart';
import '../../repositories/post_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/share_service.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/follow_button.dart';
import '../../widgets/post_widgets.dart';
import '../../widgets/report_sheet.dart';
import '../collections/save_sheet.dart';
import '../profile/edit_post_screen.dart';
import '../profile/profile_screen.dart';

class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({super.key, required this.postId, this.initial});
  final String postId;
  final Post? initial;
  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  late final Stream<Post?> _stream;
  bool _viewRecorded = false;
  Future<AppUser?>? _ownerFuture;
  Future<List<Post>>? _moreFromOwner, _moreInCategory;
  String? _futuresFor;

  @override
  void initState() {
    super.initState();
    _stream = context.read<PostRepository>().watchPost(widget.postId);
  }

  void _prepare(Post p, String me) {
    if (_futuresFor == p.id) return;
    _futuresFor = p.id;
    _loadCreatorData(p, me);
  }

  void _loadCreatorData(Post p, String me) {
    _ownerFuture = context.read<UserRepository>().getUser(p.ownerId);
    final repo = context.read<PostRepository>();
    _moreFromOwner = repo
        .fetchByOwner(p.ownerId, publicOnly: p.ownerId != me, limit: 12)
        .then((l) => l.where((x) => x.id != p.id).toList());
    _moreInCategory = repo
        .fetchPublic(category: p.category, limit: 10)
        .then((r) => r.posts.where((x) => x.id != p.id && x.ownerId != p.ownerId).toList());
  }

  void _retryCreatorData(Post p, String me) {
    setState(() {
      _futuresFor = null;
      _prepare(p, me);
    });
  }

  void _recordView(Post p, String uid) {
    if (_viewRecorded) return;
    _viewRecorded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        await context.read<PostRepository>().registerView(p, uid);
        await context.read<ActivityRepository>().recordView(uid, p.category);
      } catch (_) {}
    });
  }

  Future<void> _blockOwner(Post p) async {
    final ok = await confirmDialog(
      context,
      title: 'Block @${p.ownerUsername}?',
      message: 'Their posts will be hidden from you and they can no longer follow you or see your profile. '
          'You can unblock them in Settings.',
      confirmLabel: 'Block',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    try {
      await context.read<ModerationRepository>().block(me: me.uid, target: p.ownerId);
      if (!mounted) return;
      context.read<FollowingFeedProvider>().refresh();
      showSnack(context, 'Blocked @${p.ownerUsername}');
    } on ModerationFailure catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not block this account. Please try again.', error: true);
    }
  }

  Future<void> _delete(Post p) async {
    final ok = await confirmDialog(
      context,
      title: 'Delete this post?',
      message:
          'This permanently deletes your image. People who saved it will see it as unavailable in their collections. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<PostRepository>().delete(p.id);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Post deleted')));
    } catch (_) {
      if (mounted) showSnack(context, 'Could not delete the post. Try again.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().profile;
    final blocks = context.watch<BlocksProvider>();
    return StreamBuilder<Post?>(
      stream: _stream,
      initialData: widget.initial,
      builder: (context, snap) {
        final unavailable = snap.hasError || (snap.connectionState != ConnectionState.waiting && snap.data == null);
        if (unavailable) {
          final ownerId = widget.initial?.ownerId ?? '';
          if (me != null && ownerId.isNotEmpty && ownerId != me.uid && blocks.isHidden(ownerId)) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.block,
                title: 'This post is hidden',
                message: 'It belongs to an account you blocked, or that blocked you.',
              ),
            );
          }
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.hide_image_outlined,
              title: 'This post is no longer available',
              message: 'It may have been deleted or made private by its creator.',
            ),
          );
        }
        final post = snap.data;
        if (post == null) return Scaffold(appBar: AppBar(), body: const LoadingView());
        if (me == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'Please sign in again',
              message: 'Your profile could not be loaded. Sign out and back in to continue.',
            ),
          );
        }
        if (post.ownerId != me.uid && blocks.isHidden(post.ownerId)) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.block,
              title: 'This post is hidden',
              message: 'It belongs to an account you blocked, or that blocked you.',
            ),
          );
        }
        _prepare(post, me.uid);
        _recordView(post, me.uid);
        return _body(context, post, me);
      },
    );
  }

  Widget _body(BuildContext context, Post post, AppUser me) {
    final t = Theme.of(context);
    final isOwner = post.ownerId == me.uid;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: CustomScrollView(slivers: [
        SliverAppBar(
          pinned: true,
          actions: [
            IconButton(
              tooltip: post.isPublic ? 'Share image' : 'Private posts cannot be shared',
              icon: const Icon(Icons.share_outlined),
              onPressed: post.isPublic ? () => context.read<ShareService>().sharePost(post) : null,
            ),
            if (isOwner)
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: (v) {
                  if (v == 'edit') {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditPostScreen(post: post)));
                  } else {
                    _delete(post);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
                  PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete'))),
                ],
              )
            else
              PopupMenuButton<String>(
                tooltip: 'More options',
                onSelected: (v) {
                  if (v == 'report') {
                    showReportSheet(context, post: post);
                  } else if (v == 'block') {
                    _blockOwner(post);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'report', child: ListTile(leading: Icon(Icons.flag_outlined), title: Text('Report post'))),
                  PopupMenuItem(value: 'block', child: ListTile(leading: Icon(Icons.block), title: Text('Block user'))),
                ],
              ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _FullScreenImage(post: post))),
                child: Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: AspectRatio(aspectRatio: post.aspectRatio, child: PostImage(post: post, width: 1200)),
                  ),
                  Positioned(top: 10, left: 10, child: PostBadges(post: post)),
                ]),
              ),
              const SizedBox(height: 16),
              Text(post.heading, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                if (post.category.isNotEmpty)
                  Chip(avatar: Icon(categoryIconFor(post.category), size: 16), label: Text(post.category)),
                if (post.isSample) const Chip(avatar: Icon(Icons.auto_awesome, size: 16), label: Text('Curated sample')),
              ]),
              FutureBuilder<AppUser?>(
                future: _ownerFuture,
                builder: (c, s) {
                  final u = s.data;
                  final waiting = s.connectionState == ConnectionState.waiting;
                  final failed = s.hasError;
                  final username = (u?.username.isNotEmpty ?? false) ? u!.username : post.ownerUsername;
                  final title = u?.name ?? (username.isEmpty ? 'Glimpse creator' : username);
                  final subtitle = [
                    if (username.isNotEmpty) '@$username',
                    timeAgo(post.createdAt),
                    if (waiting) 'Loading profile…',
                    if (failed) 'Profile could not be loaded',
                  ].join(' • ');
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: UserAvatar(url: u?.photoUrl ?? '', name: title),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(subtitle),
                    trailing: waiting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : failed
                            ? IconButton(
                                tooltip: 'Retry',
                                icon: const Icon(Icons.refresh),
                                onPressed: () => _retryCreatorData(post, me.uid),
                              )
                            : u == null
                                ? const Icon(Icons.chevron_right)
                                : FollowButton(target: u, compact: true),
                    onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: post.ownerId))),
                  );
                },
              ),
              if (post.description.isNotEmpty) ...[
                Text(post.description, style: t.textTheme.bodyLarge),
                const SizedBox(height: 12),
              ],
              Row(children: [
                Icon(Icons.bookmark_outline, size: 18, color: t.colorScheme.outline),
                const SizedBox(width: 4),
                Text('${post.saveCount} saves', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(width: 16),
                Icon(Icons.visibility_outlined, size: 18, color: t.colorScheme.outline),
                const SizedBox(width: 4),
                Text('${post.viewCount} views', style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: StreamBuilder<SavedRef?>(
                    stream: context.read<CollectionRepository>().watchSavedRef(me.uid, post.id),
                    builder: (c, s) {
                      final saved = s.data != null;
                      return FilledButton.icon(
                        onPressed: () => showSaveSheet(context, post),
                        icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                        label: Text(saved ? 'Saved' : 'Save'),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: post.isPublic ? () => context.read<ShareService>().sharePost(post) : null,
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share'),
                  ),
                ),
              ]),
              if (isOwner) ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditPostScreen(post: post))),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(foregroundColor: t.colorScheme.error),
                      onPressed: () => _delete(post),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ),
        SliverToBoxAdapter(child: _more('More from ${post.ownerHandle.isEmpty ? 'this creator' : post.ownerHandle}', _moreFromOwner,
            () => _retryCreatorData(post, me.uid))),
        SliverToBoxAdapter(child: _more(post.category.isEmpty ? 'More like this' : 'More in ${post.category}', _moreInCategory,
            () => _retryCreatorData(post, me.uid))),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
          ]),
        ),
      ),
    );
  }

  Widget _more(String title, Future<List<Post>>? future, VoidCallback onRetry) => FutureBuilder<List<Post>>(
        future: future,
        builder: (c, s) {
          if (s.connectionState == ConnectionState.waiting) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Row(children: [
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 12),
                Expanded(child: Text('Loading $title…', style: Theme.of(c).textTheme.bodySmall)),
              ]),
            );
          }
          if (s.hasError) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                const Icon(Icons.cloud_off_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('Could not load $title.')),
                TextButton(onPressed: onRetry, child: const Text('Retry')),
              ]),
            );
          }
          final list = s.data ?? const <Post>[];
          if (list.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionHeader(title: title),
            PostGridInline(posts: list),
          ]);
        },
      );
}

IconData categoryIconFor(String name) {
  switch (name) {
    case 'Travel':
      return Icons.flight_takeoff_rounded;
    case 'Fashion':
      return Icons.checkroom_rounded;
    case 'Food':
      return Icons.restaurant_rounded;
    case 'Art':
      return Icons.palette_rounded;
    case 'Photography':
      return Icons.photo_camera_rounded;
    case 'Nature':
      return Icons.park_rounded;
    default:
      return Icons.chair_rounded;
  }
}

class _FullScreenImage extends StatelessWidget {
  const _FullScreenImage({required this.post});
  final Post post;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.midnightBlack,
        appBar: AppBar(backgroundColor: AppColors.midnightBlack, foregroundColor: AppColors.offWhite),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: AppNetworkImage(
              url: post.imageUrl,
              fit: BoxFit.contain,
              placeholder: const Center(child: CircularProgressIndicator()),
            ),
          ),
        ),
      );
}
