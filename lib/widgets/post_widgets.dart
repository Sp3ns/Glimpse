import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/post.dart';
import '../providers/blocks_provider.dart';
import '../screens/detail/post_detail_screen.dart';
import 'common.dart';

void openPost(BuildContext context, Post post) => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => PostDetailScreen(postId: post.id, initial: post)));

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppColors.midnightBlack.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 12, color: AppColors.offWhite),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(color: AppColors.offWhite, fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Marks sample content and private posts so they are always distinguishable.
class PostBadges extends StatelessWidget {
  const PostBadges({super.key, required this.post});
  final Post post;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 4, children: [
        if (post.isSample) const _Badge(icon: Icons.auto_awesome, label: 'Sample'),
        if (!post.isPublic) const _Badge(icon: Icons.lock_outline, label: 'Private'),
      ]);
}

class PostTile extends StatelessWidget {
  const PostTile({super.key, required this.post, this.showOwner = true});
  final Post post;
  final bool showOwner;
  @override
  Widget build(BuildContext context) {
    if (context.watch<BlocksProvider>().isHidden(post.ownerId)) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Semantics(
      button: true,
      label: '${post.heading}, ${post.category}, by ${post.ownerUsername.isEmpty ? 'unknown creator' : post.ownerUsername}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openPost(context, post),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(aspectRatio: post.aspectRatio, child: PostImage(post: post)),
            ),
            Positioned(top: 8, left: 8, child: PostBadges(post: post)),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(post.heading, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          if (showOwner)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(post.ownerHandle.isEmpty ? 'Glimpse creator' : post.ownerHandle,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ),
        ]),
      ),
    );
  }
}

int gridColumns(BuildContext context) => MediaQuery.sizeOf(context).width > 700 ? 3 : 2;

class SliverPostGrid extends StatelessWidget {
  const SliverPostGrid({super.key, required this.posts, this.showOwner = true});
  final List<Post> posts;
  final bool showOwner;
  @override
  Widget build(BuildContext context) {
    final blocks = context.watch<BlocksProvider>();
    final visible = posts.where((p) => !blocks.isHidden(p.ownerId)).toList();
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      sliver: SliverMasonryGrid.count(
        crossAxisCount: gridColumns(context),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childCount: visible.length,
        itemBuilder: (c, i) => PostTile(post: visible[i], showOwner: showOwner),
      ),
    );
  }
}

/// Non-sliver grid for use inside Columns / box adapters.
class PostGridInline extends StatelessWidget {
  const PostGridInline({super.key, required this.posts});
  final List<Post> posts;
  @override
  Widget build(BuildContext context) {
    final blocks = context.watch<BlocksProvider>();
    final visible = posts.where((p) => !blocks.isHidden(p.ownerId)).toList();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: MasonryGridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: gridColumns(context),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        itemCount: visible.length,
        itemBuilder: (c, i) => PostTile(post: visible[i]),
      ),
    );
  }
}

class HorizontalPostCard extends StatelessWidget {
  const HorizontalPostCard({super.key, required this.post, this.caption});
  final Post post;
  final String? caption;
  @override
  Widget build(BuildContext context) {
    if (context.watch<BlocksProvider>().isHidden(post.ownerId)) return const SizedBox.shrink();
    final t = Theme.of(context);
    return SizedBox(
      width: 150,
      child: Semantics(
        button: true,
        label: '${post.heading}, ${post.category}',
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => openPost(context, post),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(aspectRatio: 3 / 4, child: PostImage(post: post, width: 400)),
              ),
              Positioned(top: 6, left: 6, child: PostBadges(post: post)),
            ]),
            const SizedBox(height: 6),
            Text(post.heading, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (caption != null)
              Text(caption!, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.primary)),
          ]),
        ),
      ),
    );
  }
}

class HorizontalPostList extends StatelessWidget {
  const HorizontalPostList({super.key, required this.cards});
  final List<Widget> cards;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 250,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: cards.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) => cards[i],
        ),
      );
}
