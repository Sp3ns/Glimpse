import 'dart:async';
import '../repositories/moderation_repository.dart';
import 'user_scoped_notifier.dart';

/// Live block lists for the signed-in account.
///
/// [blocked] are the accounts this user blocked; [blockedBy] are the accounts that blocked
/// this user. Both directions are hidden everywhere in the UI, and the Firestore rules stop
/// direct reads and follows between them.
class BlocksProvider extends UserScopedNotifier {
  BlocksProvider(this._repo);
  final ModerationRepository _repo;

  Set<String> blocked = {};
  Set<String> blockedBy = {};

  StreamSubscription<Set<String>>? _blockedSub;
  StreamSubscription<Set<String>>? _blockedBySub;

  bool isBlocked(String uid) => blocked.contains(uid);
  bool isBlockedBy(String uid) => blockedBy.contains(uid);

  /// True when content from [uid] must be hidden (either direction).
  bool isHidden(String uid) => blocked.contains(uid) || blockedBy.contains(uid);

  @override
  void onUserChanged(String? uid) {
    _blockedSub?.cancel();
    _blockedBySub?.cancel();
    _blockedSub = null;
    _blockedBySub = null;
    blocked = {};
    blockedBy = {};
    notifyListeners();
    if (uid == null) return;
    _blockedSub = _repo.watchBlocked(uid).listen((s) {
      blocked = s;
      notifyListeners();
    }, onError: (_) {});
    _blockedBySub = _repo.watchBlockedBy(uid).listen((s) {
      blockedBy = s;
      notifyListeners();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _blockedSub?.cancel();
    _blockedBySub?.cancel();
    super.dispose();
  }
}
