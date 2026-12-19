import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/helpers.dart';
import '../../models/app_user.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../providers/blocks_provider.dart';
import '../../providers/following_feed_provider.dart';
import '../../repositories/follow_repository.dart';
import '../../repositories/moderation_repository.dart';
import '../../repositories/post_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/share_service.dart';
import '../../widgets/common.dart';
import '../../widgets/dialogs.dart';
import '../../widgets/follow_button.dart';
import '../../widgets/post_widgets.dart';
import '../../widgets/report_sheet.dart';
import '../notifications/notifications_screen.dart';
import '../settings/settings_screen.dart';
import 'edit_profile_screen.dart';
import 'follow_list_screen.dart';
import 'my_content_screen.dart';

/// [userId] == null (or the current user's id) shows the owner's own profile.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.userId});
  final String? userId;
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final String _uid;
  late final bool _isOwn;
  late Stream<AppUser?> _userStream;
  late Stream<List<Post>> _postsStream;
  int? _publicCount; // accurate post count for other people's profiles (aggregate query)
  int? _followers, _following; // exact totals from count() queries
  bool _countsLoading = true;
  String? _countsError;
  int _countsSeq = 0; // ignores answers from a superseded count request
  StreamSubscription<String>? _followSub;

  @override
  void initState() {
    super.initState();
    final me = context.read<AuthProvider>().profile;
    _uid = widget.userId ?? me?.uid ?? '';
    _isOwn = _uid.isNotEmpty && _uid == me?.uid;
    _load();
    _loadCounts();
    // Someone was followed or unfollowed from this screen (or a post card): refresh the totals.
    _followSub = context.read<FollowRepository>().changes.listen((id) {
      if (id == _uid) _loadCounts();
    });
  }

  @override
  void dispose() {
    _followSub?.cancel();
    super.dispose();
  }

  Future<void> _loadCounts({bool showLoading = false}) async {
    if (_uid.isEmpty) return;
    final seq = ++_countsSeq;
    if (showLoading && mounted) {
      setState(() {
        _countsLoading = true;
        _countsError = null;
      });
    }
    final repo = context.read<FollowRepository>();
    try {
      final counts = await Future.wait([repo.countFollowers(_uid), repo.countFollowing(_uid)]);
      if (!mounted || seq != _countsSeq) return;
      setState(() {
        _followers = counts[0];
        _following = counts[1];
        _countsLoading = false;
        _countsError = null;
      });
    } catch (_) {
      if (!mounted || seq != _countsSeq) return;
      setState(() {
        _countsLoading = false;
        _countsError = 'Could not load follower counts.';
      });
    }
  }

  void _load() {
    final users = context.read<UserRepository>();
    final posts = context.read<PostRepository>();
    if (_uid.isEmpty) {
      _userStream = Stream<AppUser?>.value(null);
      _postsStream = Stream<List<Post>>.value(const []);
      return;
    }
    _userStream = users.watchUser(_uid);
    _postsStream = _isOwn ? posts.watchOwn(_uid) : Stream.fromFuture(posts.fetchByOwner(_uid));
    if (!_isOwn) {
      _publicCount = null;
      posts.countByOwner(_uid).then((n) {
        if (mounted) setState(() => _publicCount = n);
      }).catchError((_) {});
    }
  }

  void _retry() {
    setState(_load);
    _loadCounts(showLoading: true);
  }

  void _openList(AppUser user, {required bool followers}) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FollowListScreen(userId: user.uid, username: user.username, followers: followers)));

  Future<void> _blockUser(AppUser target) async {
    final ok = await confirmDialog(
      context,
      title: 'Block @${target.username}?',
      message: 'They will not be able to follow you or see your profile, and their content is hidden from you. '
          'You can unblock them later in Settings.',
      confirmLabel: 'Block',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    try {
      await context.read<ModerationRepository>().block(me: me.uid, target: target.uid);
      if (!mounted) return;
      // The block removed any follow edge: rebuild the Following feed without them.
      context.read<FollowingFeedProvider>().refresh();
      showSnack(context, 'Blocked @${target.username}');
    } on ModerationFailure catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not block this account. Please try again.', error: true);
    }
  }

  Future<void> _unblockUser(String targetUid) async {
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    try {
      await context.read<ModerationRepository>().unblock(me: me.uid, target: targetUid);
      if (!mounted) return;
      // A blocked profile read is refused, so the old stream may be dead: subscribe again.
      setState(_load);
      showSnack(context, 'Account unblocked');
    } on ModerationFailure catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not unblock this account. Try again.', error: true);
    }
  }

  PopupMenuButton<String> _kebab(AppUser user) => PopupMenuButton<String>(
        tooltip: 'More options',
        onSelected: (v) {
          switch (v) {
            case 'block':
              _blockUser(user);
            case 'report':
              showReportSheet(context, user: user);
            case 'share':
              context.read<ShareService>().shareProfile(user);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'share', child: ListTile(leading: Icon(Icons.share_outlined), title: Text('Share profile'))),
          PopupMenuItem(value: 'report', child: ListTile(leading: Icon(Icons.flag_outlined), title: Text('Report user'))),
          PopupMenuItem(value: 'block', child: ListTile(leading: Icon(Icons.block), title: Text('Block user'))),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final blocks = context.watch<BlocksProvider>();
    return Scaffold(
      body: StreamBuilder<AppUser?>(
        stream: _userStream,
        builder: (context, userSnap) {
          if (userSnap.hasError) {
            // A block makes the profile unreadable: show the block state instead of a generic error.
            if (!_isOwn && blocks.isBlockedBy(_uid)) {
              return Scaffold(
                appBar: AppBar(),
                body: const EmptyState(
                  icon: Icons.person_off_outlined,
                  title: 'This profile is not available',
                  message: 'The account restricts who can view it.',
                ),
              );
            }
            if (!_isOwn && blocks.isBlocked(_uid)) {
              return Scaffold(
                appBar: AppBar(),
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.block, size: 56),
                      const SizedBox(height: 16),
                      Text('You blocked this account', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text('Their posts and profile are hidden from you.', textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      FilledButton.tonal(onPressed: () => _unblockUser(_uid), child: const Text('Unblock')),
                    ]),
                  ),
                ),
              );
            }
            return Scaffold(appBar: AppBar(), body: ErrorView(message: 'Could not load this profile.', onRetry: _retry));
          }
          if (!userSnap.hasData && userSnap.connectionState == ConnectionState.waiting) return const LoadingView();
          final user = userSnap.data;
          if (user == null) {
            return Scaffold(
              appBar: AppBar(),
              body: EmptyState(
                icon: Icons.person_off_outlined,
                title: 'Profile not found',
                message: 'This account may have been deleted, or you may need to sign in again.',
                actionLabel: _uid.isEmpty ? null : 'Try again',
                onAction: _uid.isEmpty ? null : _retry,
              ),
            );
          }
          if (!_isOwn && blocks.isBlocked(user.uid)) {
            return Scaffold(
              appBar: AppBar(title: Text('@${user.username}')),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.block, size: 56),
                    const SizedBox(height: 16),
                    Text('You blocked @${user.username}', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    const Text('Their posts and profile are hidden from you.', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    FilledButton.tonal(onPressed: () => _unblockUser(user.uid), child: const Text('Unblock')),
                  ]),
                ),
              ),
            );
          }
          if (!_isOwn && blocks.isBlockedBy(user.uid)) {
            return Scaffold(
              appBar: AppBar(title: Text('@${user.username}')),
              body: const EmptyState(
                icon: Icons.person_off_outlined,
                title: 'This profile is not available',
                message: 'The account restricts who can view it.',
              ),
            );
          }
          return StreamBuilder<List<Post>>(
            stream: _postsStream,
            builder: (context, postSnap) {
              final posts = postSnap.data ?? const <Post>[];
              final saves = posts.fold<int>(0, (a, p) => a + p.saveCount);
              return CustomScrollView(slivers: [
                SliverAppBar(
                  pinned: true,
                  title: Text(user.handle.isEmpty ? 'Profile' : user.handle, style: const TextStyle(fontWeight: FontWeight.w800)),
                  actions: _isOwn
                      ? [
                          IconButton(
                            tooltip: 'Notifications',
                            icon: const Icon(Icons.notifications_outlined),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                          ),
                          IconButton(
                            tooltip: 'Settings',
                            icon: const Icon(Icons.settings_outlined),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                          ),
                        ]
                      : [_kebab(user)],
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [t.colorScheme.primaryContainer.withValues(alpha: 0.65), t.colorScheme.surface],
                        ),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: t.colorScheme.outlineVariant),
                      ),
                      child: Column(children: [
                        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: t.colorScheme.primary, width: 2)),
                            child: UserAvatar(url: user.photoUrl, name: user.name, radius: 42),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                                  style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                              if (user.handle.isNotEmpty)
                                Text(user.handle, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                              if (user.uid == AppConfig.officialUid)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Chip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(Icons.verified, size: 16),
                                    label: Text('Official sample account'),
                                  ),
                                ),
                            ]),
                          ),
                        ]),
                        if (user.bio.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(user.bio, style: t.textTheme.bodyMedium?.copyWith(height: 1.4)),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Container(
                          decoration: BoxDecoration(color: t.colorScheme.surface, borderRadius: BorderRadius.circular(18)),
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(children: [
                            Expanded(child: _Stat(value: '${_isOwn ? posts.length : (_publicCount ?? posts.length)}', label: 'Posts')),
                            _StatDivider(color: t.colorScheme.outlineVariant),
                            Expanded(
                              child: _Stat(
                                value: _followers?.toString(),
                                label: 'Followers',
                                loading: _countsLoading,
                                onTap: () => _openList(user, followers: true),
                              ),
                            ),
                            _StatDivider(color: t.colorScheme.outlineVariant),
                            Expanded(
                              child: _Stat(
                                value: _following?.toString(),
                                label: 'Following',
                                loading: _countsLoading,
                                onTap: () => _openList(user, followers: false),
                              ),
                            ),
                          ]),
                        ),
                        if (_countsError != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _loadCounts(showLoading: true),
                              icon: const Icon(Icons.refresh, size: 16),
                              label: Text(_countsError!),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          '$saves saves received${user.createdAt == null ? '' : '  ·  Joined ${monthYear(user.createdAt!)}'}',
                          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 16),
                        if (!_isOwn)
                          SizedBox(width: double.infinity, child: FollowButton(target: user))
                        else
                          Row(children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Edit profile'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyContentScreen())),
                                icon: const Icon(Icons.grid_view_rounded),
                                label: const Text('My content'),
                              ),
                            ),
                          ]),
                      ]),
                    ),
                  ),
                ),
                SectionHeader(title: _isOwn ? 'Your creations' : 'Creations').asSliver(),
                if (postSnap.hasError)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 200,
                      child: ErrorView(message: 'Could not load posts.', onRetry: _retry),
                    ),
                  )
                else if (!postSnap.hasData)
                  const SliverToBoxAdapter(child: SizedBox(height: 200, child: LoadingView()))
                else if (posts.isEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 220,
                      child: EmptyState(
                        icon: Icons.photo_outlined,
                        title: _isOwn ? 'No creations yet' : 'No public creations yet',
                        message: _isOwn ? 'Share your first image from the Upload tab.' : 'Check back later.',
                      ),
                    ),
                  )
                else
                  SliverPostGrid(posts: posts, showOwner: false),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ]);
            },
          );
        },
      ),
    );
  }
}

extension on Widget {
  Widget asSliver() => SliverToBoxAdapter(child: this);
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(width: 1, height: 34, color: color);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.onTap, this.loading = false});
  final String? value;
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final col = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Column(children: [
        SizedBox(
          height: 22,
          child: loading
              ? const Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
              : Text(value ?? '–', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
        Text(label, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
    if (onTap == null) return col;
    return Semantics(
      button: true,
      label: loading ? 'Loading $label' : '${value ?? '–'} $label, tap to view the list',
      child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: col),
    );
  }
}
