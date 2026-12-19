import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/firestore_parse.dart';
import '../core/utils/search_utils.dart';
import '../core/utils/username_rules.dart';
import '../core/utils/validators.dart';
import '../models/app_user.dart';

class UsernameTakenException implements Exception {}

class UsernameUnchangedException implements Exception {}

/// Thrown when the 14-day IGN change cooldown has not elapsed yet.
class UsernameCooldownException implements Exception {
  UsernameCooldownException(this.availableAt);
  final DateTime? availableAt;
  Duration get remaining => availableAt == null ? Duration.zero : availableAt!.difference(DateTime.now());
}

class UserRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  Stream<AppUser?> watchUser(String uid) =>
      _users.doc(uid).snapshots().map((d) => d.exists ? AppUser.fromDoc(d) : null);

  /// Loads a profile, or null when it does not exist or the read is not
  /// allowed (blocked account, deleted profile). Callers therefore always get
  /// a value they can render a fallback for instead of an unhandled error.
  Future<AppUser?> getUser(String uid) async {
    if (uid.isEmpty) return null;
    try {
      final d = await _users.doc(uid).get();
      return d.exists ? AppUser.fromDoc(d) : null;
    } on FirebaseException {
      return null;
    }
  }

  /// Fills in fields that older or interrupted sign-ups may be missing, so an
  /// existing account shows the same information as a newly created one.
  ///
  /// Only absent/invalid values are written (never the user's real content) and
  /// every write goes through the normal security rules. Each step is
  /// best-effort and independent: a refused one never blocks the others.
  Future<void> repairProfile(AppUser u) async {
    final ref = _users.doc(u.uid);
    final m = (await ref.get()).data();
    if (m == null) return;
    final username = readFirstText([m['username'], m['usernameLower']]);
    if (username == null) return;
    final lower = username.toLowerCase();
    final rawDisplayName = readText(m['displayName'])?.trim();
    final hasDisplayName = rawDisplayName != null && rawDisplayName.isNotEmpty;
    final displayName = hasDisplayName ? rawDisplayName : username;
    final settings = readMap(m['settings']);
    const defaults = <String, bool>{
      'pushEnabled': true,
      'notifyOnSave': true,
      'notifyOnFollow': true,
      'defaultPrivate': false,
      'searchable': true,
    };

    final patch = <String, Object?>{};
    if (!hasDisplayName) {
      patch['displayName'] = displayName;
      patch['displayNameLower'] = displayName.toLowerCase();
    }
    if (m['bio'] is! String) patch['bio'] = '';
    if (m['photoUrl'] is! String) patch['photoUrl'] = '';
    if (m['photoPublicId'] is! String) patch['photoPublicId'] = '';
    if (m['interests'] is! List) patch['interests'] = <String>[];
    if (m['settings'] is Map) {
      for (final e in defaults.entries) {
        if (settings[e.key] is! bool) patch['settings.${e.key}'] = e.value;
      }
    } else {
      patch['settings'] = {for (final e in defaults.entries) e.key: settings[e.key] is bool ? settings[e.key] : e.value};
    }
    if (patch.isNotEmpty) {
      try {
        await ref.update(patch);
      } on FirebaseException {
        // A field the rules cannot validate yet stays as it is; the UI has fallbacks.
      }
    }

    // Derived search indexes are repaired on their own, because the rules only
    // accept them together with the matching name/reservation.
    if (hasDisplayName && readText(m['displayNameLower']) != displayName.toLowerCase()) {
      try {
        await ref.update({'displayNameLower': displayName.toLowerCase()});
      } on FirebaseException {/* not searchable by name until the next profile edit */}
    }
    if (readText(m['usernameLower']) != lower) {
      try {
        await ref.update({'usernameLower': lower});
      } on FirebaseException {/* not searchable by IGN until the reservation exists */}
    }
  }

  /// The usernames collection is readable by signed-in users, so availability can be checked live.
  Future<bool> isUsernameAvailable(String username) async {
    final lower = username.trim().toLowerCase();
    if (lower.isEmpty) return false;
    try {
      return !(await _db.collection('usernames').doc(lower).get()).exists;
    } on FirebaseException {
      return true; // the transaction in createProfile makes the final decision
    }
  }

  /// Creates the profile, reserves the unique username, the default collection and a welcome notification
  /// in ONE transaction, so a username can never be claimed twice.
  Future<void> createProfile({
    required String uid,
    required String username,
    required String displayName,
  }) async {
    final lower = username.toLowerCase();
    final nameRef = _db.collection('usernames').doc(lower);
    final userRef = _users.doc(uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(nameRef);
      if (snap.exists) throw UsernameTakenException();
      tx.set(nameRef, {'uid': uid, 'username': username, 'createdAt': FieldValue.serverTimestamp()});
      tx.set(userRef, {
        'username': username,
        'usernameLower': lower,
        'displayName': displayName.trim(),
        'displayNameLower': displayName.trim().toLowerCase(),
        'bio': '',
        'photoUrl': '',
        'photoPublicId': '',
        'interests': <String>[],
        'onboarded': false,
        'settings': {
          'pushEnabled': true,
          'notifyOnSave': true,
          'notifyOnFollow': true,
          'defaultPrivate': false,
          'searchable': true,
        },
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(userRef.collection('collections').doc('favorites'), {
        'name': 'Favorites',
        'itemCount': 0,
        'coverUrl': '',
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(userRef.collection('notifications').doc('welcome'), {
        'type': 'welcome',
        'title': 'Welcome to Glimpse',
        'body': 'Discover images, save them to collections and share your own.',
        'postId': '',
        'fromUid': uid,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Changes the IGN (username) in ONE transaction:
  ///   releases the old `usernames/{old}` lock, claims `usernames/{new}` and updates the profile.
  /// The 14-day cooldown, the format and the uniqueness are checked here, and again by the
  /// Firestore rules (server clock), so a tampered client cannot bypass them.
  Future<void> changeUsername({required String uid, required String newUsername}) async {
    final next = normalizeUsernameInput(newUsername);
    final invalid = Validators.username(next);
    if (invalid != null) throw ArgumentError(invalid);
    final lower = next.toLowerCase();
    final userRef = _users.doc(uid);
    final newRef = _db.collection('usernames').doc(lower);

    late String oldLower;
    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(userRef);
      if (!userSnap.exists) throw StateError('Profile not found');
      final data = userSnap.data()!;
      oldLower = data['usernameLower'] as String? ?? (data['username'] as String? ?? '').toLowerCase();
      if (oldLower == lower) throw UsernameUnchangedException();
      final changedAt = (data['usernameChangedAt'] as Timestamp?)?.toDate();
      if (!canChangeUsername(changedAt)) throw UsernameCooldownException(usernameChangeAvailableAt(changedAt));
      final nameSnap = await tx.get(newRef);
      if (nameSnap.exists) throw UsernameTakenException();
      tx.delete(_db.collection('usernames').doc(oldLower));
      tx.set(newRef, {'uid': uid, 'username': next, 'createdAt': FieldValue.serverTimestamp()});
      tx.update(userRef, {
        'username': next,
        'usernameLower': lower,
        'usernameChangedAt': FieldValue.serverTimestamp(),
      });
    });

    // Best effort: keep the creator name stored on existing posts in sync (and their search keywords).
    // A failure here must not undo the successful username change.
    try {
      await _syncPostUsernames(uid, next);
    } catch (_) {
      // Ignore: posts keep the previous display name until the next successful sync.
    }
  }

  Future<void> _syncPostUsernames(String uid, String username) async {
    final s = await _db.collection('posts').where('ownerId', isEqualTo: uid).get();
    for (var i = 0; i < s.docs.length; i += 400) {
      final b = _db.batch();
      for (final d in s.docs.skip(i).take(400)) {
        final m = d.data();
        b.update(d.reference, {
          'ownerUsername': username,
          'searchKeywords': buildSearchKeywords(
            title: m['title'] as String? ?? '',
            category: m['category'] as String? ?? '',
            username: username,
          ),
        });
      }
      await b.commit();
    }
  }

  Future<void> updateProfile(String uid,
          {required String displayName, required String bio, String? photoUrl, String? photoPublicId}) =>
      _users.doc(uid).update({
        'displayName': displayName.trim(),
        'displayNameLower': displayName.trim().toLowerCase(),
        'bio': bio.trim(),
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (photoPublicId != null) 'photoPublicId': photoPublicId,
      });

  Future<void> setInterests(String uid, List<String> interests) =>
      _users.doc(uid).update({'interests': interests, 'onboarded': true});

  /// [changes] keys are setting names, e.g. {'pushEnabled': false}.
  Future<void> updateSettings(String uid, Map<String, Object?> changes) =>
      _users.doc(uid).update({for (final e in changes.entries) 'settings.${e.key}': e.value});

  // The push token lives in a private sub-document that only its owner can read.
  DocumentReference<Map<String, dynamic>> _pushDoc(String uid) => _users.doc(uid).collection('private').doc('push');

  Future<void> setFcmToken(String uid, String token) =>
      _pushDoc(uid).set({'fcmToken': token, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> clearFcmToken(String uid) async {
    try {
      await _pushDoc(uid).delete();
    } on FirebaseException {/* nothing to clear */}
  }

  Future<List<AppUser>> searchUsers(String q) async {
    final t = normalizeUserQuery(q);
    if (t.length < 2) return [];
    // `settings.searchable == true` is part of the query so Firestore rules can enforce profile privacy.
    Future<QuerySnapshot<Map<String, dynamic>>> range(String field) => _users
        .where('settings.searchable', isEqualTo: true)
        .where(field, isGreaterThanOrEqualTo: t)
        .where(field, isLessThan: '$t\uf8ff')
        .limit(15)
        .get();
    final results = await Future.wait([range('usernameLower'), range('displayNameLower')]);
    final map = <String, AppUser>{};
    for (final s in results) {
      for (final d in s.docs) {
        final u = AppUser.fromDoc(d);
        if (u.searchable) map[u.uid] = u;
      }
    }
    return map.values.toList();
  }

  Future<void> _deleteAll(Query<Map<String, dynamic>> q) async {
    final s = await q.get();
    for (var i = 0; i < s.docs.length; i += 400) {
      final b = _db.batch();
      for (final d in s.docs.skip(i).take(400)) {
        b.delete(d.reference);
      }
      await b.commit();
    }
  }

  /// Deletes the user's own data and removes their follow relationships on both sides.
  /// Other users' saved references to the user's posts are left alone (the app shows "no longer available").
  /// Safe to run again if an earlier attempt stopped half-way.
  Future<void> deleteAllData(String uid) async {
    final u = _users.doc(uid);

    // Follow graph: remove my edge and the matching edge stored under the other account.
    final following = await u.collection('following').get();
    for (final d in following.docs) {
      final b = _db.batch();
      b.delete(d.reference);
      b.delete(_users.doc(d.id).collection('followers').doc(uid));
      b.delete(_users.doc(d.id).collection('notifications').doc('follow_$uid'));
      await b.commit();
    }
    final followers = await u.collection('followers').get();
    for (final d in followers.docs) {
      final b = _db.batch();
      b.delete(d.reference);
      b.delete(_users.doc(d.id).collection('following').doc(uid));
      await b.commit();
    }

    // Blocks I created: remove the mirrored record on the other account too.
    final blocked = await u.collection('blocked').get();
    for (final d in blocked.docs) {
      try {
        final b = _db.batch();
        b.delete(d.reference);
        b.delete(_users.doc(d.id).collection('blockedBy').doc(uid));
        await b.commit();
      } on FirebaseException {
        // Best effort: a missing mirror must not stop account deletion.
      }
    }

    await _deleteAll(_db.collection('posts').where('ownerId', isEqualTo: uid));
    final cols = await u.collection('collections').get();
    for (final c in cols.docs) {
      await _deleteAll(c.reference.collection('items'));
      await c.reference.delete();
    }
    await _deleteAll(u.collection('meta'));
    await _deleteAll(u.collection('private'));
    await _deleteAll(u.collection('notifications'));
    await u.delete();
    // Free the username by looking the reservation up by owner (works even if the profile is already gone).
    final names = await _db.collection('usernames').where('uid', isEqualTo: uid).get();
    for (final n in names.docs) {
      await n.reference.delete();
    }
  }
}
