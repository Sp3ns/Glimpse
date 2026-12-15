import 'package:cloud_firestore/cloud_firestore.dart';

/// Blocking and reporting.
///
/// Blocking writes a mirrored pair in one transaction:
///   users/{ blocker }/blocked/{ blocked }   and   users/{ blocked }/blockedBy/{ blocker }
/// and removes any follow relationship in either direction, so the two accounts stop seeing
/// each other's content. Reports are append-only documents in the top-level `reports`
/// collection; they are never readable from the app.
class ModerationRepository {
  final _db = FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> _blocked(String uid) => _user(uid).collection('blocked');
  CollectionReference<Map<String, dynamic>> _blockedBy(String uid) => _user(uid).collection('blockedBy');

  /// Accounts [uid] blocked.
  Stream<Set<String>> watchBlocked(String uid) =>
      _blocked(uid).snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  /// Accounts that blocked [uid].
  Stream<Set<String>> watchBlockedBy(String uid) =>
      _blockedBy(uid).snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  Future<void> block({required String me, required String target}) async {
    if (me == target) return;
    final blockRef = _blocked(me).doc(target);
    final blockedByRef = _blockedBy(target).doc(me);
    final myFollowing = _user(me).collection('following').doc(target);
    final theirFollower = _user(target).collection('followers').doc(me);
    final theirFollowNotif = _user(target).collection('notifications').doc('follow_$me');
    final theirFollowing = _user(target).collection('following').doc(me);
    final myFollower = _user(me).collection('followers').doc(target);
    final myFollowNotif = _user(me).collection('notifications').doc('follow_$target');

    await _db.runTransaction((tx) async {
      final existing = await tx.get(blockRef);
      if (existing.exists) return; // idempotent
      tx.set(blockRef, {'uid': target, 'createdAt': FieldValue.serverTimestamp()});
      tx.set(blockedByRef, {'blocker': me, 'createdAt': FieldValue.serverTimestamp()});
      // Stop both directions of following (a block always wins over a follow).
      tx.delete(myFollowing);
      tx.delete(theirFollower);
      tx.delete(theirFollowNotif);
      tx.delete(theirFollowing);
      tx.delete(myFollower);
      tx.delete(myFollowNotif);
    });
  }

  Future<void> unblock({required String me, required String target}) async {
    final b = _db.batch();
    b.delete(_blocked(me).doc(target));
    b.delete(_blockedBy(target).doc(me));
    await b.commit();
  }

  /// Files a report. The deterministic id means a second report of the same target by the
  /// same user cannot be created (the rules only allow `create`).
  Future<void> report({
    required String reporterId,
    required String type, // 'post' | 'user'
    required String targetId,
    required String targetOwnerId,
    required String reason,
    String details = '',
  }) =>
      _db.collection('reports').doc('${type}_${targetId}_$reporterId').set({
        'type': type,
        'targetId': targetId,
        'targetOwnerId': targetOwnerId,
        'reporterId': reporterId,
        'reason': reason,
        'details': details.trim(),
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
}
