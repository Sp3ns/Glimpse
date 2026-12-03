import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/utils/helpers.dart';
import '../../models/app_user.dart';
import '../../models/post.dart';
import '../../providers/auth_provider.dart';
import '../../repositories/follow_repository.dart';
import '../../repositories/post_repository.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/follow_button.dart';
import '../../widgets/post_widgets.dart';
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
  StreamSubscription<String>? _followSub;

  @override
  void initState() {
    super.initState();
    final me = context.read<AuthProvider>().profile!;
    _uid = widget.userId ?? me.uid;
    _isOwn = _uid == me.uid;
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

  void _loadCounts() {
    final repo = context.read<FollowRepository>();
    repo.countFollowers(_uid).then((n) {
      if (mounted) setState(() => _followers = n);
    }).catchError((_) {});
    repo.countFollowing(_uid).then((n) {
      if (mounted) setState(() => _following = n);
    }).catchError((_) {});
  }

  void _load() {
    final users = context.read<UserRepository>();
    final posts = context.read<PostRepository>();
    _userStream = users.watchUser(_uid);
    _postsStream = _isOwn ? posts.watchOwn(_uid) : Stream.fromFuture(posts.fetchByOwner(_uid));
    if (!_isOwn) {
      posts.countByOwner(_uid).then((n) {
        if (mounted) setState(() => _publicCount = n);
      }).catchError((_) {});
    }
  }

  void _openList(AppUser user, {required bool followers}) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FollowListScreen(userId: user.uid, username: user.username, followers: followers)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      body: StreamBuilder<AppUser?>(
        stream: _userStream,
        builder: (context, userSnap) {
          if (userSnap.hasError) return Scaffold(appBar: AppBar(), body: ErrorView(message: 'Could not load this profile.', onRetry: () => setState(_load)));
          if (!userSnap.hasData && userSnap.connectionState == ConnectionState.waiting) return const LoadingView();
          final user = userSnap.data;
          if (user == null) return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.person_off_outlined, title: 'Profile not found'));
          return StreamBuilder<List<Post>>(
            stream: _postsStream,
            builder: (context, postSnap) {
              final posts = postSnap.data ?? const <Post>[];
              final saves = posts.fold<int>(0, (a, p) => a + p.saveCount);
              return CustomScrollView(slivers: [
                SliverAppBar(
                  pinned: true,
                  title: Text('@${user.username}', style: const TextStyle(fontWeight: FontWeight.w800)),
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
                      : null,
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      UserAvatar(url: user.photoUrl, name: user.displayName, radius: 48),
                      const SizedBox(height: 12),
                      Text(user.displayName, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                      Text('@${user.username}', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      if (user.uid == AppConfig.officialUid)
                        const Padding(padding: EdgeInsets.only(top: 8), child: Chip(avatar: Icon(Icons.verified, size: 16), label: Text('Official sample account'))),
                      if (user.bio.isNotEmpty) ...[const SizedBox(height: 12), Text(user.bio, textAlign: TextAlign.center)],
                      const SizedBox(height: 16),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _Stat(value: '${_isOwn ? posts.length : (_publicCount ?? posts.length)}', label: 'Posts'),
                        _Stat(
                          value: _followers == null ? '-' : '$_followers',
                          label: 'Followers',
                          onTap: () => _openList(user, followers: true),
                        ),
                        _Stat(
                          value: _following == null ? '-' : '$_following',
                          label: 'Following',
                          onTap: () => _openList(user, followers: false),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      Text(
                        '$saves saves received${user.createdAt == null ? '' : '  ·  Joined ${monthYear(user.createdAt!)}'}',
                        style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                      ),
                      if (!_isOwn) ...[
                        const SizedBox(height: 16),
                        FollowButton(target: user),
                      ],
                      if (_isOwn) ...[
                        const SizedBox(height: 16),
                        Row(children: [
                          Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen())), icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile'))),
                          const SizedBox(width: 12),
                          Expanded(child: OutlinedButton.icon(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyContentScreen())), icon: const Icon(Icons.grid_view_rounded), label: const Text('My content'))),
                        ]),
                      ],
                    ]),
                  ),
                ),
                SectionHeader(title: _isOwn ? 'Your creations' : 'Creations').asSliver(),
                if (postSnap.hasError)
                  const SliverToBoxAdapter(child: SizedBox(height: 200, child: ErrorView(message: 'Could not load posts.')))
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

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.onTap});
  final String value, label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final col = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(children: [
        Text(value, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
    if (onTap == null) return col;
    return Semantics(
      button: true,
      label: '$value $label, tap to view the list',
      child: InkWell(borderRadius: BorderRadius.circular(12), onTap: onTap, child: col),
    );
  }
}
