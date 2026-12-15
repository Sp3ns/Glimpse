import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/blocks_provider.dart';
import '../../providers/search_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/post_widgets.dart';
import '../profile/profile_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.initialCategory});
  final String? initialCategory;
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _ctrl = TextEditingController();
  late final SearchProvider _sp;

  @override
  void initState() {
    super.initState();
    _sp = context.read<SearchProvider>();
    _ctrl.text = _sp.query;
    if (widget.initialCategory != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _sp.setCategory(widget.initialCategory));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sp = context.watch<SearchProvider>();
    final hasQuery = sp.query.trim().isNotEmpty;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: SearchBar(
            controller: _ctrl,
            autoFocus: widget.initialCategory == null,
            hintText: 'Title, category, creator or @username',
            textInputAction: TextInputAction.search,
            elevation: const WidgetStatePropertyAll(0),
            backgroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.surface),
            side: WidgetStatePropertyAll(BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
            leading: const Icon(Icons.search),
            trailing: [
              if (hasQuery)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _ctrl.clear();
                    sp.setQuery('');
                  },
                ),
            ],
            onChanged: sp.setQuery,
            onSubmitted: (_) => sp.remember(),
          ),
          actions: const [SizedBox(width: 8)],
          bottom: TabBar(tabs: [
            Tab(text: 'Images${sp.hasCriteria ? ' (${sp.posts.length})' : ''}'),
            Tab(text: 'People${hasQuery ? ' (${sp.people.length})' : ''}'),
          ]),
        ),
        body: Column(children: [
          const SizedBox(height: 8),
          CategoryChips(selected: sp.category, onSelected: sp.setCategory),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(children: [
              const Text('Sort:'),
              const SizedBox(width: 8),
              SegmentedButton<SearchSort>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: [
                  ButtonSegment(value: SearchSort.relevance, label: Text(hasQuery ? 'Best match' : 'Default')),
                  const ButtonSegment(value: SearchSort.newest, label: Text('Newest')),
                  const ButtonSegment(value: SearchSort.popular, label: Text('Popular')),
                ],
                selected: {sp.sort},
                onSelectionChanged: (s) => sp.setSort(s.first),
              ),
            ]),
          ),
          const Divider(height: 16),
          Expanded(
            child: TabBarView(children: [_images(context, sp), _people(context, sp)]),
          ),
        ]),
      ),
    );
  }

  Widget _images(BuildContext context, SearchProvider sp) {
    if (!sp.hasCriteria) return _landing(context, sp);
    if (sp.loading && sp.posts.isEmpty) return const LoadingView(label: 'Searching...');
    if (sp.error != null) return ErrorView(message: sp.error!, onRetry: () => sp.setQuery(sp.query, immediate: true));
    if (sp.posts.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: sp.query.trim().isEmpty ? 'No images in this category yet' : 'No results for "${sp.query.trim()}"',
        message: 'Try a different keyword, check the spelling, or clear the filters.',
        actionLabel: sp.category != null ? 'Clear category' : null,
        onAction: () => sp.setCategory(null),
      );
    }
    return CustomScrollView(slivers: [
      const SliverToBoxAdapter(child: SizedBox(height: 4)),
      SliverPostGrid(posts: sp.posts),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ]);
  }

  Widget _people(BuildContext context, SearchProvider sp) {
    if (sp.query.trim().isEmpty) {
      return const EmptyState(icon: Icons.people_outline, title: 'Find creators', message: 'Type a name or @username to find people.');
    }
    if (sp.loading && sp.people.isEmpty) return const LoadingView();
    final blocks = context.watch<BlocksProvider>();
    final people = sp.people.where((u) => !blocks.isHidden(u.uid)).toList();
    if (people.isEmpty) {
      return EmptyState(icon: Icons.person_search_outlined, title: 'No people found', message: 'No creators match "${sp.query.trim()}".');
    }
    return ListView.builder(
      itemCount: people.length,
      itemBuilder: (c, i) {
        final u = people[i];
        return ListTile(
          leading: UserAvatar(url: u.photoUrl, name: u.displayName),
          title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('@${u.username}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: u.uid))),
        );
      },
    );
  }

  Widget _landing(BuildContext context, SearchProvider sp) {
    final t = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (sp.recent.isNotEmpty) ...[
        Text('Recent searches', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final r in sp.recent)
            ActionChip(
              avatar: const Icon(Icons.history, size: 18),
              label: Text(r),
              onPressed: () {
                _ctrl.text = r;
                sp.setQuery(r, immediate: true);
              },
            ),
        ]),
        const SizedBox(height: 24),
      ],
      Text('Search tips', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('• Search by image title, e.g. "sunset"\n• Search by category, e.g. "interior"\n• Search a creator with their @username\n• Pick a category above to browse it'),
    ]);
  }
}
