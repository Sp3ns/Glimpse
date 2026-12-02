import 'dart:async';
import '../models/collection.dart';
import '../repositories/collection_repository.dart';
import '../core/utils/validators.dart';
import 'user_scoped_notifier.dart';

class CollectionsProvider extends UserScopedNotifier {
  CollectionsProvider(this._repo);
  final CollectionRepository _repo;
  List<PostCollection> collections = [];
  bool loading = false;
  String? error;
  StreamSubscription<List<PostCollection>>? _sub;

  @override
  void onUserChanged(String? uid) {
    _sub?.cancel();
    collections = [];
    error = null;
    loading = uid != null;
    notifyListeners();
    if (uid == null) return;
    _sub = _repo.watchCollections(uid).listen((c) {
      collections = c;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (_) {
      loading = false;
      error = 'Could not load your collections.';
      notifyListeners();
    });
  }

  Iterable<String> get names => collections.map((c) => c.name);

  /// Returns (id, errorMessage).
  Future<(String?, String?)> create(String name) async {
    final v = Validators.collectionName(name, existing: names);
    if (v != null) return (null, v);
    try {
      return (await _repo.create(uid!, name), null);
    } catch (_) {
      return (null, 'Could not create the collection. Try again.');
    }
  }

  Future<String?> rename(PostCollection c, String name) async {
    final v = Validators.collectionName(name, existing: names, current: c.name);
    if (v != null) return v;
    try {
      await _repo.rename(uid!, c.id, name);
      return null;
    } catch (_) {
      return 'Could not rename the collection.';
    }
  }

  Future<String?> delete(String id) async {
    try {
      await _repo.deleteCollection(me: user!, cid: id);
      return null;
    } catch (_) {
      return 'Could not delete the collection. Try again.';
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
