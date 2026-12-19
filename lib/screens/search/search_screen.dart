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
          title: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SearchBar(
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
          ),
          bottom: TabBar(tabs: [
            Tab(text: 'Images${sp.hasCriteria ? ' (${sp.posts.length})' : ''}'),
            Tab(text: 'People${hasQuery ? ' (${sp.people.length})' : ''}'),
          ]),
        ),
        body: TabBarView(children: [_images(context, sp), _people(context, sp)]),
      ),
    );
  }

  Widget _images(BuildContext context, SearchProvider sp) {
    // The category and sort filters shape the image results only, so they live
    // inside this tab instead of above both tabs.
    final filters = Column(children: [
      const SizedBox(height: 8),
      CategoryChips(selected: sp.category, onSelected: sp.setCategory),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          Text(
            sp.hasCriteria ? '${sp.posts.length} result${sp.posts.length == 1 ? '' : 's'}' : 'Browse by category',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const Spacer(),
          _SortMenu(value: sp.sort, onChanged: sp.setSort),
        ]),
      ),
      const SizedBox(height: 8),
    ]);

    Widget content;
    if (!sp.hasCriteria) {
      content = _landing(context, sp);
    } else if (sp.loading && sp.posts.isEmpty) {
      content = const LoadingView(label: 'Searching...');
    } else if (sp.error != null) {
      content = ErrorView(message: sp.error!, onRetry: () => sp.setQuery(sp.query, immediate: true));
    } else if (sp.posts.isEmpty) {
      content = EmptyState(
        icon: Icons.search_off_rounded,
        title: sp.query.trim().isEmpty ? 'No images in this category yet' : 'No results for "${sp.query.trim()}"',
        message: 'Try a different keyword, check the spelling, or clear the filters.',
        actionLabel: sp.category != null ? 'Clear category' : null,
        onAction: () => sp.setCategory(null),
      );
    } else {
      content = CustomScrollView(slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
        SliverPostGrid(posts: sp.posts),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]);
    }
    return Column(children: [filters, Expanded(child: content)]);
  }

  Widget _people(BuildContext context, SearchProvider sp) {
    if (sp.query.trim().isEmpty) {
      return const EmptyState(
          icon: Icons.people_outline, title: 'Find creators', message: 'Type a name or @username to find people.');
    }
    if (sp.loading && sp.people.isEmpty) return const LoadingView();
    final blocks = context.watch<BlocksProvider>();
    final people = sp.people.where((u) => !blocks.isHidden(u.uid)).toList();
    if (people.isEmpty) {
      return EmptyState(
          icon: Icons.person_search_outlined,
          title: 'No people found',
          message: 'No creators match "${sp.query.trim()}".');
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: people.length,
      separatorBuilder: (_, __) => const Divider(indent: 72, endIndent: 16),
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
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      if (sp.recent.isNotEmpty) ...[
        Text('Recent searches', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 4, children: [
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
      Text('Search tips', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      const _Tip(icon: Icons.image_outlined, text: 'Search by image title, e.g. "sunset"'),
      const _Tip(icon: Icons.category_outlined, text: 'Search by category, e.g. "interior"'),
      const _Tip(icon: Icons.alternate_email, text: 'Find a creator with their @username'),
      const _Tip(icon: Icons.tune_rounded, text: 'Pick a category above to browse it'),
    ]);
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Icon(icon, size: 18, color: t.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: t.textTheme.bodyMedium)),
      ]),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.value, required this.onChanged});
  final SearchSort value;
  final ValueChanged<SearchSort> onChanged;

  static const _labels = {
    SearchSort.relevance: 'Best match',
    SearchSort.newest: 'Newest',
    SearchSort.popular: 'Popular',
  };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return PopupMenuButton<SearchSort>(
      tooltip: 'Sort results',
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final s in SearchSort.values)
          PopupMenuItem(
            value: s,
            child: Row(children: [
              Icon(s == value ? Icons.check : null, size: 18, color: t.colorScheme.primary),
              const SizedBox(width: 8),
              Text(_labels[s]!),
            ]),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: t.colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: t.colorScheme.outlineVariant),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.swap_vert_rounded, size: 16, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(_labels[value]!, style: t.textTheme.labelMedium),
        ]),
      ),
    );
  }
}
