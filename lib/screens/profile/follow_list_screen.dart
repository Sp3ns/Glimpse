import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/app_user.dart';
import '../../providers/blocks_provider.dart';
import '../../repositories/follow_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/follow_button.dart';
import 'profile_screen.dart';

/// Followers (followers: true) or Following (followers: false) of [userId], newest first, paginated.
class FollowListScreen extends StatefulWidget {
  const FollowListScreen({super.key, required this.userId, required this.username, required this.followers});
  final String userId, username;
  final bool followers;

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  final _scroll = ScrollController();
  final List<AppUser> _items = [];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _loading = true, _loadingMore = false, _hasMore = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) _more();
    });
    _first();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _first() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final page = await context.read<FollowRepository>().fetchPage(widget.userId, followers: widget.followers);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.users);
        _cursor = page.cursor;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load this list. Check your connection and try again.';
      });
    }
  }

  Future<void> _more() async {
    if (_loadingMore || !_hasMore || _loading) return;
    setState(() => _loadingMore = true);
    try {
      final page = await context.read<FollowRepository>().fetchPage(widget.userId, followers: widget.followers, after: _cursor);
      if (!mounted) return;
      final seen = _items.map((u) => u.uid).toSet();
      setState(() {
        _items.addAll(page.users.where((u) => !seen.contains(u.uid)));
        _cursor = page.cursor;
        _hasMore = page.hasMore;
      });
    } catch (_) {
      if (mounted) showSnack(context, 'Could not load more people.', error: true);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final blocks = context.watch<BlocksProvider>();
    final visible = _items.where((u) => !blocks.isHidden(u.uid)).toList();
    final title = widget.followers ? 'Followers' : 'Following';
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          Text('@${widget.username}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ]),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorView(message: _error!, onRetry: _first)
              : _items.isEmpty
                  ? EmptyState(
                      icon: Icons.people_outline,
                      title: widget.followers ? 'No followers yet' : 'Not following anyone yet',
                      message: widget.followers ? 'When people follow this account they will appear here.' : 'Accounts followed will appear here.',
                    )
                  : RefreshIndicator(
                      onRefresh: _first,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 640),
                          child: ListView.separated(
                            controller: _scroll,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: visible.length + (_loadingMore ? 1 : 0),
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (c, i) {
                              if (i >= visible.length) {
                                return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                              }
                              final u = visible[i];
                              return ListTile(
                                minVerticalPadding: 10,
                                leading: UserAvatar(url: u.photoUrl, name: u.displayName, radius: 24),
                                title: Text(u.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('@${u.username}'),
                                trailing: FollowButton(target: u, compact: true),
                                onTap: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: u.uid))),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
    );
  }
}
