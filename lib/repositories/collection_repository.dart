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
        tx.set(savedRef, {
          'postId': post.id,
          'category': post.category,
          'ownerId': post.ownerId,
          'collectionIds': [cid],
          'savedAt': FieldValue.serverTimestamp(),
        });
        if (post.ownerId != me.uid) tx.update(postRef, {'saveCount': FieldValue.increment(1)});
      } else {
        tx.update(savedRef, {'collectionIds': FieldValue.arrayUnion([cid])});
      }
      return first;
    });

    if (!firstSave) return;
    try {
      await activity.recordSave(me.uid, post.category, 1);
      if (post.ownerId != me.uid) {
        final owner = await users.getUser(post.ownerId);
        if (owner != null && owner.notifyOnSave) {
          await notifications.send(
            toUid: post.ownerId,
            fromUid: me.uid,
            type: 'save',
            title: 'Your image was saved',
            body: '@${me.username} saved "${post.title}"',
            postId: post.id,
          );
        }
      }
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
    String? ownerId;

    final fullyUnsaved = await _db.runTransaction<bool>((tx) async {
      final item = await tx.get(itemRef);
      if (!item.exists) return false;
      final saved = await tx.get(savedRef);
      category = item.data()?['category'] as String?;
      ownerId = (saved.data()?['ownerId'] as String?) ?? post?.ownerId;
      tx.delete(itemRef);
      tx.update(colRef, {'itemCount': FieldValue.increment(-1)});
      final ids = List<String>.from((saved.data()?['collectionIds'] as List?) ?? const [])..remove(cid);
      if (ids.isEmpty) {
        if (saved.exists) tx.delete(savedRef);
        return true;
      }
      tx.update(savedRef, {'collectionIds': FieldValue.arrayRemove([cid])});
      return false;
    });

    final cat = category;
    if (fullyUnsaved) {
      // Best effort and outside the transaction: the post may be deleted or private by now. Rules allow a
      // -1 on saveCount for any post, and never below zero, so counts stay consistent without exposing it.
      final owner = ownerId;
      if (owner != null && owner != me.uid) {
        try {
          await postRef.update({'saveCount': FieldValue.increment(-1)});
        } catch (_) {}
      }
      if (cat != null) {
        try {
          await activity.recordSave(me.uid, cat, -1);
        } catch (_) {}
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
