import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/search_utils.dart';
import '../models/app_user.dart';
import '../models/post.dart';
import '../services/cloudinary_service.dart';

typedef Snap = DocumentSnapshot<Map<String, dynamic>>;

class PostPage {
  const PostPage(this.posts, this.cursor, this.hasMore);
  final List<Post> posts;
  final Snap? cursor;
  final bool hasMore;
}

class PostRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col => _db.collection('posts');
  static final Set<String> _viewedThisSession = {};

  Query<Map<String, dynamic>> _public() => _col.where('visibility', isEqualTo: 'public');

  Future<PostPage> fetchPublic({String? category, Snap? after, int limit = 20}) async {
    var q = _public();
    if (category != null) q = q.where('category', isEqualTo: category);
    q = q.orderBy('createdAt', descending: true).limit(limit);
    if (after != null) q = q.startAfterDocument(after);
    final s = await q.get();
    return PostPage(s.docs.map(Post.fromDoc).toList(), s.docs.isEmpty ? after : s.docs.last, s.docs.length == limit);
  }

  Future<List<Post>> fetchTopPublic({int limit = 60}) async {
    final s = await _public().orderBy('saveCount', descending: true).limit(limit).get();
    return s.docs.map(Post.fromDoc).toList();
  }

  Future<List<Post>> fetchByOwner(String uid, {bool publicOnly = true, int limit = 60}) async {
    var q = _col.where('ownerId', isEqualTo: uid);
    if (publicOnly) q = q.where('visibility', isEqualTo: 'public');
    final s = await q.orderBy('createdAt', descending: true).limit(limit).get();
    return s.docs.map(Post.fromDoc).toList();
  }

  Stream<List<Post>> watchOwn(String uid) => _col
      .where('ownerId', isEqualTo: uid)
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Post.fromDoc).toList());

  /// Returns null if the post was deleted or is not visible to the current user.
  Future<Post?> getPost(String id) async {
    try {
      final d = await _col.doc(id).get();
      return d.exists ? Post.fromDoc(d) : null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  Stream<Post?> watchPost(String id) =>
      _col.doc(id).snapshots().map((d) => d.exists ? Post.fromDoc(d) : null);

  /// Keyword search over title, category and creator username (see buildSearchKeywords).
  Future<List<Post>> search(String raw, {String? category}) async {
    final terms = tokenize(raw).map(normalizeTerm).toList();
    if (terms.isEmpty) return [];
    final primary = terms.reduce((a, b) => a.length >= b.length ? a : b);
    var q = _public();
    if (category != null) q = q.where('category', isEqualTo: category);
    final s = await q.where('searchKeywords', arrayContains: primary).limit(120).get();

    final scored = <MapEntry<Post, double>>[];
    for (final d in s.docs) {
      final kw = Set<String>.from(d.data()['searchKeywords'] as List? ?? const []);
      if (!terms.every(kw.contains)) continue;
      final p = Post.fromDoc(d);
      final titleTokens = tokenize(p.title);
      var score = 0.0;
      for (final t in terms) {
        if (titleTokens.contains(t)) {
          score += 3;
        } else if (titleTokens.any((w) => w.startsWith(t))) {
          score += 2;
        } else {
          score += 1;
        }
      }
      score += log(1 + p.saveCount) * 0.1;
      scored.add(MapEntry(p, score));
    }
    scored.sort((a, b) => b.value.compareTo(a.value));
    return scored.map((e) => e.key).toList();
  }

  Future<Post> create({
    required AppUser owner,
    required String title,
    required String description,
    required String category,
    required CloudinaryUpload image,
    required bool isPublic,
  }) async {
    final ref = _col.doc();
    await ref.set({
      'ownerId': owner.uid,
      'ownerUsername': owner.username,
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'imageUrl': image.url,
      'cloudinaryPublicId': image.publicId,
      'width': image.width,
      'height': image.height,
      'isSample': false,
      'visibility': isPublic ? 'public' : 'private',
      'saveCount': 0,
      'viewCount': 0,
      'searchKeywords': buildSearchKeywords(title: title, category: category, username: owner.username),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return Post.fromDoc(await ref.get());
  }

  Future<void> update(Post p,
          {required String title, required String description, required String category, required bool isPublic}) =>
      _col.doc(p.id).update({
        'title': title.trim(),
        'description': description.trim(),
        'category': category,
        'visibility': isPublic ? 'public' : 'private',
        'searchKeywords': buildSearchKeywords(title: title, category: category, username: p.ownerUsername),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// Deletes only the post document. The Cloud Function removes the Cloudinary asset.
  /// Other users' saved references are intentionally untouched.
  Future<void> delete(String id) => _col.doc(id).delete();

  Future<void> registerView(Post p, String uid) async {
    if (p.ownerId == uid || !p.isPublic || !_viewedThisSession.add(p.id)) return;
    try {
      await _col.doc(p.id).update({'viewCount': FieldValue.increment(1)});
    } catch (_) {}
  }
}
