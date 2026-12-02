import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/helpers.dart';

class Post {
  const Post({
    required this.id,
    required this.ownerId,
    required this.ownerUsername,
    required this.title,
    this.description = '',
    required this.category,
    required this.imageUrl,
    this.publicId = '',
    this.width = 1000,
    this.height = 1000,
    this.isSample = false,
    this.visibility = 'public',
    this.saveCount = 0,
    this.viewCount = 0,
    required this.createdAt,
  });

  final String id, ownerId, ownerUsername, title, description, category, imageUrl, publicId, visibility;
  final int width, height, saveCount, viewCount;
  final bool isSample;
  final DateTime createdAt;

  bool get isPublic => visibility == 'public';
  double get aspectRatio => (width / (height == 0 ? 1 : height)).clamp(0.62, 1.6).toDouble();
  String thumb([int w = 600]) => cldTransform(imageUrl, 'c_limit,w_$w,q_auto,f_auto');

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Post(
      id: d.id,
      ownerId: m['ownerId'] as String? ?? '',
      ownerUsername: m['ownerUsername'] as String? ?? '',
      title: m['title'] as String? ?? '',
      description: m['description'] as String? ?? '',
      category: m['category'] as String? ?? '',
      imageUrl: m['imageUrl'] as String? ?? '',
      publicId: m['cloudinaryPublicId'] as String? ?? '',
      width: (m['width'] as num?)?.toInt() ?? 1000,
      height: (m['height'] as num?)?.toInt() ?? 1000,
      isSample: m['isSample'] as bool? ?? false,
      visibility: m['visibility'] as String? ?? 'public',
      saveCount: (m['saveCount'] as num?)?.toInt() ?? 0,
      viewCount: (m['viewCount'] as num?)?.toInt() ?? 0,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
