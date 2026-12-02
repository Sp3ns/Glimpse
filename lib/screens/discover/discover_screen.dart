import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/discover_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../search/search_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});
  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 700) {
        context.read<DiscoverProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.watch<DiscoverProvider>();
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: d.refresh,
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              snap: true,
              title: const Text('Discover', style: TextStyle(fontWeight: FontWeight.w800)),
              actions: [
                IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SearchScreen())),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: CategoryChips(selected: d.category, onSelected: d.setCategory),
                ),
              ),
            ),
            if (d.posts.isEmpty && d.loading)
              const SliverFillRemaining(hasScrollBody: false, child: LoadingView(label: 'Loading images...'))
            else if (d.posts.isEmpty && d.error != null)
              SliverFillRemaining(hasScrollBody: false, child: ErrorView(message: d.error!, onRetry: d.refresh))
            else if (d.posts.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.image_not_supported_outlined,
                  title: 'No images here yet',
                  message: d.category == null ? 'Be the first to share something.' : 'Nothing in ${d.category} yet. Try another category.',
                  actionLabel: d.category == null ? null : 'Show all',
                  onAction: () => d.setCategory(null),
                ),
              )
            else ...[
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              SliverPostGrid(posts: d.posts),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: d.loading
                        ? const CircularProgressIndicator()
                        : d.error != null
                            ? TextButton.icon(onPressed: d.loadMore, icon: const Icon(Icons.refresh), label: const Text('Could not load more. Retry'))
                            : d.hasMore
                                ? const SizedBox.shrink()
                                : Text("You've seen everything", style: TextStyle(color: Theme.of(context).colorScheme.outline)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
