import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import 'notification_repository.dart';
import 'user_repository.dart';

class FollowPage {
  const FollowPage(this.users, this.cursor, this.hasMore);
  final List<AppUser> users;
  final DocumentSnapshot<Map<String, dynamic>>? cursor;
  final bool hasMore;
}

/// The follow graph, stored as two mirrored documents written in ONE transaction:
///   users/{me}/following/{target}  and  users/{target}/followers/{me}
/// Follower and following totals are NOT stored as counters (nothing for a client to tamper with, nothing
/// to drift); they are read with Firestore count() queries, which are exact and cheap.
/// The security rules only allow the pair to be created together, and only by the follower.
class FollowRepository {
  FollowRepository(this._users);
  final UserRepository _users;
  final _db = FirebaseFirestore.instance;
  final _changes = StreamController<String>.broadcast();

  /// Emits the id of the account whose follower list just changed (after a follow or unfollow).
  Stream<String> get changes => _changes.stream;

  CollectionReference<Map<String, dynamic>> _following(String uid) => _db.collection('users').doc(uid).collection('following');
  CollectionReference<Map<String, dynamic>> _followers(String uid) => _db.collection('users').doc(uid).collection('followers');

  Stream<bool> watchIsFollowing(String me, String target) =>
      _following(me).doc(target).snapshots().map((d) => d.exists);

  Future<int> countFollowers(String uid) async => (await _followers(uid).count().get()).count ?? 0;
  Future<int> countFollowing(String uid) async => (await _following(uid).count().get()).count ?? 0;

  /// Ids of the accounts [uid] follows (used by the Following feed).
  Future<List<String>> fetchFollowingIds(String uid, {int limit = 600}) async {
    final s = await _following(uid).orderBy('createdAt', descending: true).limit(limit).get();
    return s.docs.map((d) => d.id).toList();
  }

  /// A page of the people who follow [uid] (followers: true) or whom [uid] follows (followers: false).
  Future<FollowPage> fetchPage(String uid,
      {required bool followers, DocumentSnapshot<Map<String, dynamic>>? after, int limit = 30}) async {
    var q = (followers ? _followers(uid) : _following(uid)).orderBy('createdAt', descending: true).limit(limit);
    if (after != null) q = q.startAfterDocument(after);
    final s = await q.get();
    final users = await Future.wait(s.docs.map((d) => _users.getUser(d.id)));
    return FollowPage(users.whereType<AppUser>().toList(), s.docs.isEmpty ? after : s.docs.last, s.docs.length == limit);
  }

  /// Follows [target]. Idempotent: following twice changes nothing. Returns false if nothing was written.
  Future<bool> follow({required AppUser me, required AppUser target}) async {
    if (me.uid == target.uid) throw StateError('self-follow');
    final followingRef = _following(me.uid).doc(target.uid);
    final followerRef = _followers(target.uid).doc(me.uid);
    final notifRef = _db.collection('users').doc(target.uid).collection('notifications').doc('follow_${me.uid}');
    final wrote = await _db.runTransaction<bool>((tx) async {
      final existing = await tx.get(followingRef);
      if (existing.exists) return false; // no duplicate relationships
      tx.set(followingRef, {'uid': target.uid, 'createdAt': FieldValue.serverTimestamp()});
      tx.set(followerRef, {'uid': me.uid, 'createdAt': FieldValue.serverTimestamp()});
      if (target.notifyOnFollow) {
        tx.set(
          notifRef,
          NotificationRepository.payload(
            fromUid: me.uid,
            type: 'follow',
            title: 'New follower',
            body: '@${me.username} started following you',
          ),
        );
      }
      return true;
    });
    if (wrote) {
      _changes.add(target.uid);
      _changes.add(me.uid);
    }
    return wrote;
  }

  Future<bool> unfollow({required AppUser me, required AppUser target}) async {
    if (me.uid == target.uid) return false;
    final followingRef = _following(me.uid).doc(target.uid);
    final followerRef = _followers(target.uid).doc(me.uid);
    final notifRef = _db.collection('users').doc(target.uid).collection('notifications').doc('follow_${me.uid}');
    final wrote = await _db.runTransaction<bool>((tx) async {
      final existing = await tx.get(followingRef);
      if (!existing.exists) return false;
      tx.delete(followingRef);
      tx.delete(followerRef);
      tx.delete(notifRef); // the sender may remove their own follow notification
      return true;
    });
    if (wrote) {
      _changes.add(target.uid);
      _changes.add(me.uid);
    }
    return wrote;
  }
}
