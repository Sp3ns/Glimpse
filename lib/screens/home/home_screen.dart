import 'package:flutter/material.dart';
import '../../widgets/glimpse_logo.dart';
import 'package:provider/provider.dart';
import '../../core/constants.dart';
import '../../core/utils/helpers.dart';
import '../../providers/auth_provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../notifications/notifications_screen.dart';
import '../profile/my_content_screen.dart';
import '../search/search_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _search(BuildContext c, {String? category}) => Navigator.of(c).push(
      MaterialPageRoute(builder: (_) => SearchScreen(initialCategory: category)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final user = context.watch<AuthProvider>().profile;
    final home = context.watch<HomeProvider>();
    final unread = context.select<NotificationsProvider, int>((n) => n.unreadCount);
    final first = (user?.displayName ?? '').trim().split(' ').first;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: home.refreshAll,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              title: const GlimpseLogo(size: 32, showWordmark: true),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  icon: Badge(
                    isLabelVisible: unread > 0,
                    label: Text('$unread'),
                    child: const Icon(Icons.notifications_outlined),
                  ),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${greeting()}${first.isEmpty ? '' : ', $first'}',
                      style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Semantics(
                    button: true,
                    label: 'Search images, creators and categories',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _search(context),
                      child: Container(
                        height: 52,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: t.colorScheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(children: [
                          Icon(Icons.search, color: t.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 12),
                          Text('Search images, creators, categories',
                              style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
                        ]),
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
                          onPressed: () => _search(context, category: c.name),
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
      ),
    );
  }

  Widget _recommended(BuildContext context, HomeProvider home) {
    if (home.recsLoading && home.recommended.isEmpty) return const SizedBox(height: 200, child: LoadingView());
    if (home.recsError != null && home.recommended.isEmpty) {
      return SizedBox(height: 220, child: ErrorView(message: home.recsError!, onRetry: home.refreshAll));
    }
    if (home.recommended.isEmpty) {
      return const _HintBox(icon: Icons.explore_outlined, text: 'Nothing to recommend yet. Explore the Discover tab.');
    }
    return HorizontalPostList(cards: [
      for (final r in home.recommended) HorizontalPostCard(post: r.post, caption: r.reason),
    ]);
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
