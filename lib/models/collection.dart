import 'package:cloud_firestore/cloud_firestore.dart';

class PostCollection {
  const PostCollection({required this.id, required this.name, this.itemCount = 0, this.coverUrl = ''});
  final String id, name, coverUrl;
  final int itemCount;
  factory PostCollection.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return PostCollection(
      id: d.id,
      name: m['name'] as String? ?? '',
      itemCount: (m['itemCount'] as num?)?.toInt() ?? 0,
      coverUrl: m['coverUrl'] as String? ?? '',
    );
  }
}

/// A reference to a post inside a collection. The post itself is never copied.
class CollectionItem {
  const CollectionItem({required this.postId, required this.category});
  final String postId, category;
  factory CollectionItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      CollectionItem(postId: d.id, category: d.data()?['category'] as String? ?? '');
}

/// Per-user index of saved posts (which collections contain each post).
class SavedRef {
  const SavedRef({required this.postId, required this.category, required this.collectionIds});
  final String postId, category;
  final List<String> collectionIds;
  factory SavedRef.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return SavedRef(
      postId: d.id,
      category: m['category'] as String? ?? '',
      collectionIds: List<String>.from(m['collectionIds'] as List? ?? const []),
    );
  }
}
