import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_user.dart';
import '../models/collection.dart';
import '../models/post.dart';
import 'activity_repository.dart';
import 'notification_repository.dart';
import 'post_repository.dart';
import 'user_repository.dart';

/// Saving creates a *reference* (users/{uid}/collections/{cid}/items/{postId}); posts are never copied.
class CollectionRepository {
  CollectionRepository({
    required this.posts,
    required this.users,
    required this.activity,
    required this.notifications,
  });
  final PostRepository posts;
  final UserRepository users;
  final ActivityRepository activity;
  final NotificationRepository notifications;
  final _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _cols(String uid) =>
      _db.collection('users').doc(uid).collection('collections');
  CollectionReference<Map<String, dynamic>> _saved(String uid) =>
      _db.collection('users').doc(uid).collection('saved');

  Stream<List<PostCollection>> watchCollections(String uid) => _cols(uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(PostCollection.fromDoc).toList());

  Future<String> create(String uid, String name) async {
    final ref = _cols(uid).doc();
    await ref.set({
      'name': name.trim(),
      'itemCount': 0,
      'coverUrl': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> rename(String uid, String id, String name) =>
      _cols(uid).doc(id).update({'name': name.trim()});

  Stream<List<CollectionItem>> watchItems(String uid, String cid) => _cols(uid)
      .doc(cid)
      .collection('items')
      .orderBy('savedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(CollectionItem.fromDoc).toList());

  Stream<List<SavedRef>> watchSaved(String uid, {int limit = 12}) => _saved(uid)
      .orderBy('savedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(SavedRef.fromDoc).toList());

  Stream<SavedRef?> watchSavedRef(String uid, String postId) =>
      _saved(uid).doc(postId).snapshots().map((d) => d.exists ? SavedRef.fromDoc(d) : null);

  Future<List<SavedRef>> fetchSavedRefs(String uid, {int limit = 300}) async {
    final s = await _saved(uid).orderBy('savedAt', descending: true).limit(limit).get();
    return s.docs.map(SavedRef.fromDoc).toList();
  }

  Future<void> addToCollection({required AppUser me, required Post post, required String cid}) async {
    final colRef = _cols(me.uid).doc(cid);
    final itemRef = colRef.collection('items').doc(post.id);
    final savedRef = _saved(me.uid).doc(post.id);
    final postRef = _db.collection('posts').doc(post.id);
    // A save counts (and notifies the creator) only for someone else's public post.
    final counted = post.isPublic && post.ownerId != me.uid;
    AppUser? owner;
    if (counted) {
      try {
        owner = await users.getUser(post.ownerId);
      } catch (_) {}
    }
    final notifyOwner = counted && owner != null && owner.notifyOnSave;

    final firstSave = await _db.runTransaction<bool>((tx) async {
      final item = await tx.get(itemRef);
      if (item.exists) return false;
      final saved = await tx.get(savedRef);
      final col = await tx.get(colRef);
      final first = !saved.exists;
      tx.set(itemRef, {'postId': post.id, 'category': post.category, 'savedAt': FieldValue.serverTimestamp()});
      tx.update(colRef, {
        'itemCount': FieldValue.increment(1),
        if (((col.data()?['coverUrl'] as String?) ?? '').isEmpty) 'coverUrl': post.thumb(500),
      });
      if (first) {
        // `counted` records whether this save is included in the post's saveCount, so un-saving reverses exactly that.
        tx.set(savedRef, {
          'postId': post.id,
          'category': post.category,
          'ownerId': post.ownerId,
          'collectionIds': [cid],
          'counted': counted,
          'savedAt': FieldValue.serverTimestamp(),
        });
        if (counted) tx.update(postRef, {'saveCount': FieldValue.increment(1)});
      } else {
        tx.update(savedRef, {'collectionIds': FieldValue.arrayUnion([cid])});
      }
      return first;
    });

    if (!firstSave) return;

    // The notification is written after the save (the rules require the saved document to exist).
    // It is best effort: a blocked or disabled inbox must never fail the save itself.
    if (notifyOwner) {
      try {
        await notifications.ref(post.ownerId, 'save_${me.uid}_${post.id}').set(
              NotificationRepository.payload(
                fromUid: me.uid,
                type: 'save',
                title: 'Your image was saved',
                body: '@${me.username} saved "${post.title}"',
                postId: post.id,
              ),
            );
      } catch (_) {/* optional side effect */}
    }
    try {
      await activity.recordSave(me.uid, post.category, 1);
    } catch (_) {/* side effects must never fail the save */}
  }

  /// [post] may be null when the original no longer exists or is no longer visible.
  Future<void> removeFromCollection({
    required AppUser me,
    required String postId,
    required String cid,
    Post? post,
  }) async {
    final colRef = _cols(me.uid).doc(cid);
    final itemRef = colRef.collection('items').doc(postId);
    final savedRef = _saved(me.uid).doc(postId);
    final postRef = _db.collection('posts').doc(postId);
    String? category;

    final fullyUnsaved = await _db.runTransaction<bool>((tx) async {
      final item = await tx.get(itemRef);
      if (!item.exists) return false;
      final saved = await tx.get(savedRef);
      final ids = List<String>.from((saved.data()?['collectionIds'] as List?) ?? const [])..remove(cid);
      final last = ids.isEmpty;
      // Reads must come before writes in a transaction: look at the post only if its count has to go down.
      final wasCounted = saved.exists && last && saved.data()?['counted'] == true;
      final postSnap = wasCounted ? await tx.get(postRef) : null;
      category = item.data()?['category'] as String?;
      tx.delete(itemRef);
      tx.update(colRef, {'itemCount': FieldValue.increment(-1)});
      if (last) {
        if (saved.exists) tx.delete(savedRef);
        if (postSnap != null && postSnap.exists && ((postSnap.data()?['saveCount'] as num?) ?? 0) > 0) {
          tx.update(postRef, {'saveCount': FieldValue.increment(-1)});
        }
        return true;
      }
      tx.update(savedRef, {'collectionIds': FieldValue.arrayRemove([cid])});
      return false;
    });

    final cat = category;
    if (fullyUnsaved && cat != null) {
      try {
        await activity.recordSave(me.uid, cat, -1);
      } catch (_) {}
    }
  }

  /// Un-saves everything for [uid], reversing the counted saves on other people's posts. Used before an account
  /// is deleted. Each save is handled in its own transaction so one missing post never blocks the rest.
  Future<void> removeAllSaves(String uid) async {
    while (true) {
      final page = await _saved(uid).limit(50).get();
      if (page.docs.isEmpty) return;
      for (final d in page.docs) {
        final postRef = _db.collection('posts').doc(d.id);
        await _db.runTransaction((tx) async {
          final saved = await tx.get(d.reference);
          if (!saved.exists) return;
          final counted = saved.data()?['counted'] == true;
          final p = counted ? await tx.get(postRef) : null;
          tx.delete(d.reference);
          if (p != null && p.exists && ((p.data()?['saveCount'] as num?) ?? 0) > 0) {
            tx.update(postRef, {'saveCount': FieldValue.increment(-1)});
          }
        });
      }
    }
  }

  /// Removes the collection and the current user's references only. Original posts are never touched.
  Future<void> deleteCollection({required AppUser me, required String cid}) async {
    final colRef = _cols(me.uid).doc(cid);
    final items = await colRef.collection('items').get();
    for (final d in items.docs) {
      final post = await posts.getPost(d.id);
      await removeFromCollection(me: me, postId: d.id, cid: cid, post: post);
    }
    await colRef.delete();
  }
}
