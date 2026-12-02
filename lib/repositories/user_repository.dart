import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/search_utils.dart';
import '../models/app_user.dart';

class UsernameTakenException implements Exception {}

class UserRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  Stream<AppUser?> watchUser(String uid) =>
      _users.doc(uid).snapshots().map((d) => d.exists ? AppUser.fromDoc(d) : null);

  Future<AppUser?> getUser(String uid) async {
    try {
      final d = await _users.doc(uid).get();
      return d.exists ? AppUser.fromDoc(d) : null;
    } on FirebaseException {
      return null;
    }
  }

  /// Creates the profile, reserves the unique username, a default collection and a welcome notification atomically.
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
        'interests': <String>[],
        'onboarded': false,
        'settings': {
          'pushEnabled': true,
          'notifyOnSave': true,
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
      tx.set(userRef.collection('notifications').doc(), {
        'type': 'welcome',
        'title': 'Welcome to Glimpse',
        'body': 'Discover images, save them to collections and share your own.',
        'fromUid': uid,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateProfile(String uid, {required String displayName, required String bio, String? photoUrl}) =>
      _users.doc(uid).update({
        'displayName': displayName.trim(),
        'displayNameLower': displayName.trim().toLowerCase(),
        'bio': bio.trim(),
        if (photoUrl != null) 'photoUrl': photoUrl,
      });

  Future<void> setInterests(String uid, List<String> interests) =>
      _users.doc(uid).update({'interests': interests, 'onboarded': true});

  /// [changes] keys are setting names, e.g. {'pushEnabled': false}.
  Future<void> updateSettings(String uid, Map<String, Object?> changes) =>
      _users.doc(uid).update({for (final e in changes.entries) 'settings.${e.key}': e.value});

  // The push token lives in a private sub-document that only its owner (and the Cloud Function) can read.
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

  /// Deletes only the user's own data. Other users' saved references to the user's posts are left alone.
  Future<void> deleteAllData(String uid) async {
    final u = _users.doc(uid);
    await _deleteAll(_db.collection('posts').where('ownerId', isEqualTo: uid));
    final cols = await u.collection('collections').get();
    for (final c in cols.docs) {
      await _deleteAll(c.reference.collection('items'));
      await c.reference.delete();
    }
    await _deleteAll(u.collection('saved'));
    await _deleteAll(u.collection('meta'));
    await _deleteAll(u.collection('private'));
    await _deleteAll(u.collection('notifications'));
    final me = await u.get();
    final lower = me.data()?['usernameLower'] as String?;
    await u.delete();
    if (lower != null) await _db.collection('usernames').doc(lower).delete();
  }
}
