import '../models/post.dart';
import '../repositories/post_repository.dart';
import 'user_scoped_notifier.dart';

class DiscoverProvider extends UserScopedNotifier {
  DiscoverProvider(this._repo);
  final PostRepository _repo;
  String? category;
  List<Post> posts = [];
  bool loading = false, hasMore = true;
  String? error;
  Snap? _cursor;
  int _token = 0;

  @override
  void onUserChanged(String? uid) {
    category = null;
    if (uid == null) {
      _token++;
      posts = [];
      loading = false;
      notifyListeners();
      return;
    }
    refresh();
  }

  void setCategory(String? c) {
    if (c == category) return;
    category = c;
    refresh();
  }

  Future<void> refresh() async {
    _token++;
    posts = [];
    _cursor = null;
    hasMore = true;
    error = null;
    loading = false;
    notifyListeners();
    await loadMore();
  }

  Future<void> loadMore() async {
    if (loading || !hasMore || uid == null) return;
    final t = _token;
    loading = true;
    notifyListeners();
    try {
      final page = await _repo.fetchPublic(category: category, after: _cursor);
      if (t != _token) return;
      posts = [...posts, ...page.posts];
      _cursor = page.cursor;
      hasMore = page.hasMore;
      error = null;
    } catch (_) {
      if (t != _token) return;
      error = 'Could not load images. Check your connection and try again.';
    } finally {
      if (t == _token) {
        loading = false;
        notifyListeners();
      }
    }
  }
}
