import 'package:cloud_firestore/cloud_firestore.dart';

/// A block/unblock that could not be completed, with a message safe to show to the user.
class ModerationFailure implements Exception {
  const ModerationFailure(this.message, {this.cause});
  final String message;
  final Object? cause;

  @override
  String toString() => 'ModerationFailure($message)';
}

/// Blocking and reporting.
///
/// Blocking writes a mirrored pair:
///   users/{ blocker }/blocked/{ blocked }   and   users/{ blocked }/blockedBy/{ blocker }
/// so the two accounts stop seeing each other's content, and then removes any follow
/// relationship in either direction (best effort: the block itself already hides both
/// accounts, so a stale follow edge must never fail the block).
/// Reports are append-only documents in the top-level `reports` collection; they are
/// never readable from the app.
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

  static String _messageFor(FirebaseException e) => switch (e.code) {
        'permission-denied' => 'You are not allowed to block this account.',
        'unavailable' || 'network-request-failed' || 'deadline-exceeded' =>
          'Network problem. Check your connection and try again.',
        'not-found' => 'This account no longer exists.',
        'aborted' || 'failed-precondition' => 'The block could not be completed. Please try again.',
        _ => 'Could not block this account. Please try again.',
      };

  Future<void> block({required String me, required String target}) async {
    if (me == target) return;
    final blockRef = _blocked(me).doc(target);
    final blockedByRef = _blockedBy(target).doc(me);

    // A deleted account can never be blocked (the rules require the profile to exist),
    // so say so instead of surfacing a generic permission error. A denied read means
    // one side already blocked the other: that is fine, the block below still applies.
    try {
      final targetDoc = await _user(target).get();
      if (!targetDoc.exists) throw const ModerationFailure('This account no longer exists.');
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') throw ModerationFailure(_messageFor(e), cause: e);
    }

    Future<void> writePair() => _db.runTransaction((tx) async {
          final existing = await tx.get(blockRef);
          if (existing.exists) return; // idempotent
          tx.set(blockRef, {'uid': target, 'createdAt': FieldValue.serverTimestamp()});
          tx.set(blockedByRef, {'blocker': me, 'createdAt': FieldValue.serverTimestamp()});
        });

    try {
      await writePair();
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') throw ModerationFailure(_messageFor(e), cause: e);
      // The mirror document may already exist (for example when the other account
      // blocked us first, so writing it again is an update the rules refuse).
      // In that case the pair is already half there and only our own side is missing.
      try {
        await _db.runTransaction((tx) async {
          final existing = await tx.get(blockRef);
          if (existing.exists) return;
          tx.set(blockRef, {'uid': target, 'createdAt': FieldValue.serverTimestamp()});
        });
      } on FirebaseException catch (e2) {
        throw ModerationFailure(_messageFor(e2), cause: e2);
      }
    }

    // The block already hides both accounts; dropping the follow edges and their
    // notifications is tidy-up that must never turn a successful block into an error.
    await _tryDelete([
      _user(me).collection('following').doc(target),
      _user(target).collection('followers').doc(me),
    ]);
    await _tryDelete([
      _user(target).collection('following').doc(me),
      _user(me).collection('followers').doc(target),
    ]);
    await _tryDelete([_user(target).collection('notifications').doc('follow_$me')]);
    await _tryDelete([_user(me).collection('notifications').doc('follow_$target')]);
  }

  Future<void> unblock({required String me, required String target}) async {
    try {
      final b = _db.batch();
      b.delete(_blocked(me).doc(target));
      b.delete(_blockedBy(target).doc(me));
      await b.commit();
    } on FirebaseException catch (e) {
      throw ModerationFailure(
          e.code == 'permission-denied' ? 'You are not allowed to unblock this account.' : _messageFor(e),
          cause: e);
    }
  }

  /// Deletes documents that may not exist and may not be ours to delete.
  /// Any refusal is ignored: best-effort clean-up only.
  Future<void> _tryDelete(List<DocumentReference<Map<String, dynamic>>> refs) async {
    try {
      final b = _db.batch();
      for (final r in refs) {
        b.delete(r);
      }
      await b.commit();
    } on FirebaseException {
      // Ignored on purpose (stale or foreign follow data).
    }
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
