import 'package:flutter/material.dart';
import '../../widgets/glimpse_logo.dart';
import 'package:provider/provider.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/helpers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/blocks_provider.dart';
import '../../providers/following_feed_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../notifications/notifications_screen.dart';
import '../profile/my_content_screen.dart';
import '../search/search_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final np = context.watch<NotificationsProvider>();
    final blocks = context.watch<BlocksProvider>();
    final unread = np.items
        .where((n) => !n.read && (n.fromUid == null || !blocks.isHidden(n.fromUid!)))
        .length;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const GlimpseLogo(size: 32, showWordmark: true),
          actions: [
            IconButton(
              tooltip: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text(unread > 9 ? '9+' : '$unread'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
            ),
            const SizedBox(width: 4),
          ],
          bottom: const TabBar(tabs: [Tab(text: 'For You'), Tab(text: 'Following')]),
        ),
        body: const TabBarView(children: [_ForYouTab(), _FollowingTab()]),
      ),
    );
  }
}

void _openSearch(BuildContext c, {String? category}) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => SearchScreen(initialCategory: category)));

/// The original Home content (recommendations, categories, recently saved, your uploads), unchanged in behaviour.
class _ForYouTab extends StatelessWidget {
  const _ForYouTab();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final user = context.watch<AuthProvider>().profile;
    final home = context.watch<HomeProvider>();
    final first = (user?.displayName ?? '').trim().split(' ').first;

    return RefreshIndicator(
      onRefresh: home.refreshAll,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    UserAvatar(url: user?.photoUrl ?? '', name: user?.displayName ?? '', radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(text: greeting()),
                            if (first.isNotEmpty)
                              TextSpan(
                                text: ', $first',
                                style: TextStyle(color: t.colorScheme.primary),
                              ),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text('What will you discover today?',
                            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 18),
                  Semantics(
                    button: true,
                    label: 'Search images, creators and categories',
                    child: Material(
                      color: t.colorScheme.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        onTap: () => _openSearch(context),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: t.colorScheme.outlineVariant),
                          ),
                          child: Row(children: [
                            Icon(Icons.search_rounded, color: t.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Search images, creators, categories',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                            ),
                            Icon(Icons.tune_rounded, size: 18, color: t.colorScheme.outline),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SliverToBoxAdapter(child: SectionHeader(title: 'Categories')),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final c in kCategories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: Icon(c.icon, size: 18),
                          label: Text(c.name),
                          onPressed: () => _openSearch(context, category: c.name),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Recommended for You',
                subtitle: home.personalized
                    ? 'Based on your interests, saves and views'
                    : 'Popular right now. Pick interests in Settings to personalize.',
              ),
            ),
            SliverToBoxAdapter(child: _recommended(context, home)),
            SliverToBoxAdapter(child: SectionHeader(title: 'Recently saved')),
            SliverToBoxAdapter(
              child: home.recentSaved.isEmpty
                  ? const _HintBox(icon: Icons.bookmark_border, text: 'Images you save will appear here.')
                  : HorizontalPostList(cards: [for (final p in home.recentSaved) HorizontalPostCard(post: p)]),
            ),
            SliverToBoxAdapter(
              child: SectionHeader(
                title: 'Your uploads',
                onSeeAll: home.myPosts.isEmpty
                    ? null
                    : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyContentScreen())),
              ),
            ),
            SliverToBoxAdapter(
              child: home.myPostsLoading
                  ? const SizedBox(height: 120, child: LoadingView())
                  : home.myPosts.isEmpty
                      ? const _HintBox(icon: Icons.add_photo_alternate_outlined, text: 'Use the Upload tab to share your first image.')
                      : HorizontalPostList(cards: [for (final p in home.myPosts.take(10)) HorizontalPostCard(post: p)]),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
      ),
    );
  }

  Widget _recommended(BuildContext context, HomeProvider home) {
    if (home.recsLoading && home.recommended.isEmpty) return const SizedBox(height: 200, child: LoadingView());
    if (home.recsError != null && home.recommended.isEmpty) {
      return ConstrainedBox(constraints: const BoxConstraints(minHeight: 220), child: ErrorView(message: home.recsError!, onRetry: home.refreshAll));
    }
    if (home.recommended.isEmpty) {
      return const _HintBox(icon: Icons.explore_outlined, text: 'Nothing to recommend yet. Explore the Discover tab.');
    }
    return HorizontalPostList(cards: [
      for (final r in home.recommended) HorizontalPostCard(post: r.post, caption: r.reason),
    ]);
  }
}

/// Chronological feed of PUBLIC posts from followed creators (newest first, paginated).
class _FollowingTab extends StatelessWidget {
  const _FollowingTab();

  @override
  Widget build(BuildContext context) {
    final feed = context.watch<FollowingFeedProvider>();

    Widget body;
    if (feed.loading && feed.posts.isEmpty) {
      body = const LoadingView(label: 'Loading your feed...');
    } else if (feed.error != null && feed.posts.isEmpty) {
      body = ErrorView(message: feed.error!, onRetry: feed.refresh);
    } else if (!feed.followsAnyone) {
      body = EmptyState(
        icon: Icons.people_outline,
        title: 'Follow creators to build your feed',
        message: 'Their latest public posts will appear here, newest first.',
        actionLabel: 'Find creators',
        onAction: () => _openSearch(context),
      );
    } else if (feed.posts.isEmpty) {
      body = const EmptyState(
        icon: Icons.photo_library_outlined,
        title: 'No new posts yet',
        message: 'The creators you follow have not shared public posts yet. Pull down to refresh.',
      );
    } else {
      body = NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels >= n.metrics.maxScrollExtent - 400) feed.loadMore();
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverPostGrid(posts: feed.posts),
            SliverToBoxAdapter(child: _FeedFooter(feed: feed)),
          ],
        ),
      );
    }
    // Pull-to-refresh also works on the empty / error states.
    return RefreshIndicator(
      onRefresh: feed.refresh,
      child: feed.posts.isEmpty
          ? LayoutBuilder(
              builder: (c, box) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(height: box.maxHeight, child: body),
              ),
            )
          : body,
    );
  }
}

class _FeedFooter extends StatelessWidget {
  const _FeedFooter({required this.feed});
  final FollowingFeedProvider feed;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (feed.loadingMore) {
      return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
    }
    if (feed.moreError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(child: TextButton.icon(onPressed: feed.loadMore, icon: const Icon(Icons.refresh), label: Text('${feed.moreError} Tap to retry'))),
      );
    }
    if (!feed.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(child: Text("You're all caught up", style: TextStyle(color: t.colorScheme.onSurfaceVariant))),
      );
    }
    return const SizedBox(height: 24);
  }
}


class _HintBox extends StatelessWidget {
  const _HintBox({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.colorScheme.outlineVariant),
        ),
        child: Row(children: [
          Icon(icon, color: t.colorScheme.outline),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: t.colorScheme.onSurfaceVariant))),
        ]),
      ),
    );
  }
}
