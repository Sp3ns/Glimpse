import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/feed_pager.dart';
import '../models/post.dart';
import '../repositories/follow_repository.dart';
import '../repositories/post_repository.dart';
import 'user_scoped_notifier.dart';

/// Chronological feed of PUBLIC posts from the accounts the signed-in user follows.
class FollowingFeedProvider extends UserScopedNotifier {
  FollowingFeedProvider(this._posts, this._follows);
  final PostRepository _posts;
  final FollowRepository _follows;
  static const int pageSize = 20;

  List<Post> posts = [];
  bool loading = false, loadingMore = false, hasMore = false, loadedOnce = false, followsAnyone = true;
  String? error, moreError;

  FollowingFeedPager? _pager;
  int _generation = 0; // ignores answers from refreshes that were superseded

  @override
  void onUserChanged(String? uid) {
    _generation++;
    _pager = null;
    posts = [];
    loading = false;
    loadingMore = false;
    hasMore = false;
    loadedOnce = false;
    followsAnyone = true;
    error = null;
    moreError = null;
    notifyListeners();
    if (uid != null) refresh();
  }

  /// Rebuilds the feed from scratch (pull-to-refresh, retry, after following/unfollowing someone).
  Future<void> refresh() async {
    final me = uid;
    if (me == null) return;
    final gen = ++_generation;
    loading = posts.isEmpty;
    error = null;
    moreError = null;
    notifyListeners();
    try {
      final ids = await _follows.fetchFollowingIds(me);
      if (gen != _generation) return;
      followsAnyone = ids.isNotEmpty;
      final pager = FollowingFeedPager(followedIds: ids, fetch: _fetchChunk);
      final first = await pager.nextPage(pageSize);
      if (gen != _generation) return;
      _pager = pager;
      posts = first;
      hasMore = pager.hasMore;
      loadedOnce = true;
    } catch (_) {
      if (gen != _generation) return;
      error = 'Could not load your Following feed. Check your connection and try again.';
    } finally {
      if (gen == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final pager = _pager;
    if (pager == null || loadingMore || loading || !hasMore) return;
    final gen = _generation;
    loadingMore = true;
    moreError = null;
    notifyListeners();
    try {
      final next = await pager.nextPage(pageSize);
      if (gen != _generation) return;
      final seen = posts.map((p) => p.id).toSet();
      posts = [...posts, ...next.where((p) => !seen.contains(p.id))];
      hasMore = pager.hasMore;
    } catch (_) {
      if (gen != _generation) return;
      moreError = 'Could not load more posts.';
    } finally {
      if (gen == _generation) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<ChunkPage> _fetchChunk(List<String> owners, Object? cursor, int limit) async {
    final page = await _posts.fetchPublicByOwners(owners, after: cursor as DocumentSnapshot<Map<String, dynamic>>?, limit: limit);
    return ChunkPage(page.posts, page.cursor, page.hasMore);
  }
}
