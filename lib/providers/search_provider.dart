import 'dart:async';
import '../models/app_user.dart';
import '../models/post.dart';
import '../repositories/post_repository.dart';
import '../repositories/user_repository.dart';
import 'user_scoped_notifier.dart';

enum SearchSort { relevance, newest, popular }

class SearchProvider extends UserScopedNotifier {
  SearchProvider(this._posts, this._users);
  final PostRepository _posts;
  final UserRepository _users;

  String query = '';
  String? category;
  SearchSort sort = SearchSort.relevance;
  List<Post> posts = [];
  List<AppUser> people = [];
  bool loading = false;
  String? error;
  final List<String> recent = [];
  List<Post> _base = [];
  Timer? _debounce;
  int _token = 0;

  bool get hasCriteria => query.trim().isNotEmpty || category != null;

  @override
  void onUserChanged(String? uid) {
    _debounce?.cancel();
    _token++;
    query = '';
    category = null;
    sort = SearchSort.relevance;
    posts = [];
    people = [];
    _base = [];
    recent.clear();
    loading = false;
    error = null;
    notifyListeners();
  }

  void setQuery(String q, {bool immediate = false}) {
    query = q;
    _debounce?.cancel();
    if (!hasCriteria) {
      _token++;
      posts = [];
      people = [];
      _base = [];
      loading = false;
      error = null;
      notifyListeners();
      return;
    }
    loading = true;
    notifyListeners();
    _debounce = Timer(immediate ? Duration.zero : const Duration(milliseconds: 450), _run);
  }

  void setCategory(String? c) {
    category = c;
    setQuery(query, immediate: true);
  }

  void setSort(SearchSort s) {
    sort = s;
    _applySort();
    notifyListeners();
  }

  void remember() {
    final q = query.trim();
    if (q.isEmpty) return;
    recent
      ..remove(q)
      ..insert(0, q);
    if (recent.length > 8) recent.removeLast();
    notifyListeners();
  }

  void _applySort() {
    posts = [..._base];
    if (sort == SearchSort.newest) {
      posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else if (sort == SearchSort.popular) {
      posts.sort((a, b) => (b.saveCount * 3 + b.viewCount).compareTo(a.saveCount * 3 + a.viewCount));
    }
  }

  Future<void> _run() async {
    final t = ++_token;
    try {
      final q = query.trim();
      List<Post> p;
      List<AppUser> u = [];
      if (q.isEmpty) {
        p = (await _posts.fetchPublic(category: category, limit: 40)).posts;
      } else {
        final r = await Future.wait([_posts.search(q, category: category), _users.searchUsers(q)]);
        p = r[0] as List<Post>;
        u = (r[1] as List<AppUser>).where((x) => x.uid != uid).toList();
      }
      if (t != _token) return;
      _base = p;
      people = u;
      _applySort();
      error = null;
    } catch (_) {
      if (t != _token) return;
      error = 'Search failed. Check your connection and try again.';
    } finally {
      if (t == _token) {
        loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
