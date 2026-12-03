import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/post.dart';
import '../repositories/collection_repository.dart';
import '../repositories/post_repository.dart';
import '../services/recommendation_service.dart';
import 'user_scoped_notifier.dart';

class HomeProvider extends UserScopedNotifier {
  HomeProvider(this._posts, this._collections, this._recs);
  final PostRepository _posts;
  final CollectionRepository _collections;
  final RecommendationService _recs;

  List<ScoredPost> recommended = [];
  bool personalized = false, recsLoading = false;
  String? recsError;
  List<Post> recentSaved = [];
  List<Post> myPosts = [];
  bool myPostsLoading = false;

  StreamSubscription<List<Post>>? _mySub;
  StreamSubscription<dynamic>? _savedSub;
  DateTime? _lastRecs;
  int _recsGen = 0; // only the newest request may write results (fixes overlapping refreshes)
  bool _firstSaved = true;
  List<String> _interests = const [];

  @override
  void onUserChanged(String? uid) {
    _mySub?.cancel();
    _savedSub?.cancel();
    _recsGen++; // invalidate requests that were started for the previous account
    recommended = [];
    recentSaved = [];
    myPosts = [];
    recsError = null;
    personalized = false;
    _lastRecs = null;
    _firstSaved = true;
    myPostsLoading = uid != null;
    notifyListeners();
    if (uid == null) return;
    _interests = user?.interests ?? const [];

    _mySub = _posts.watchOwn(uid).listen((l) {
      myPosts = l;
      myPostsLoading = false;
      notifyListeners();
    }, onError: (_) {
      myPostsLoading = false;
      notifyListeners();
    });

    _savedSub = _collections.watchSaved(uid, limit: 24).listen((refs) async {
      final ps = await Future.wait(refs.map((r) => _posts.getPost(r.postId)));
      if (this.uid != uid) return;
      // Some references may point at deleted or private posts: ask for extra and keep the first 10 that load.
      recentSaved = ps.whereType<Post>().take(10).toList();
      notifyListeners();
      if (!_firstSaved) refreshRecommendations(force: true);
      _firstSaved = false;
    }, onError: (_) {});

    refreshRecommendations(force: true);
  }

  @override
  void onUserUpdated(AppUser? u) {
    if (u != null && !listEquals(_interests, u.interests)) {
      _interests = u.interests;
      scheduleMicrotask(() => refreshRecommendations(force: true));
    }
  }

  Future<void> refreshAll() => refreshRecommendations(force: true);

  Future<void> refreshRecommendations({bool force = false}) async {
    final u = user;
    if (u == null) return;
    if (!force && _lastRecs != null && DateTime.now().difference(_lastRecs!) < const Duration(seconds: 10)) return;
    _lastRecs = DateTime.now();
    final gen = ++_recsGen;
    recsLoading = recommended.isEmpty;
    notifyListeners();
    try {
      final r = await _recs.forUser(u);
      if (uid != u.uid || gen != _recsGen) return;
      recommended = r.items;
      personalized = r.personalized;
      recsError = null;
    } catch (e) {
      debugPrint('Home recommendations failed: $e');
      if (uid != u.uid || gen != _recsGen) return;
      recsError = 'Could not load recommendations.';
    } finally {
      if (gen == _recsGen) {
        recsLoading = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _mySub?.cancel();
    _savedSub?.cancel();
    super.dispose();
  }
}
