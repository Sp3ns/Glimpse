import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/firestore_parse.dart';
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

  /// A headline that is always safe to render.
  String get heading => title.trim().isEmpty ? 'Untitled' : title;

  /// `@creator`, or empty when the post has no creator name (older records).
  String get ownerHandle => ownerUsername.trim().isEmpty ? '' : '@${ownerUsername.trim()}';

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      Post.fromMap(d.id, d.data() ?? const {});

  /// Tolerant parser: a missing or mistyped field falls back to a neutral value
  /// instead of throwing and blanking the whole post screen.
  factory Post.fromMap(String id, Map<String, dynamic> m) {
    final width = readInt(m['width']) ?? 1000;
    final height = readInt(m['height']) ?? 1000;
    return Post(
      id: id,
      ownerId: readText(m['ownerId']) ?? '',
      ownerUsername: readFirstText([m['ownerUsername'], m['username']]) ?? '',
      title: readText(m['title']) ?? '',
      description: readText(m['description']) ?? '',
      category: readText(m['category']) ?? '',
      imageUrl: readText(m['imageUrl']) ?? '',
      publicId: readText(m['cloudinaryPublicId']) ?? '',
      width: width <= 0 ? 1000 : width,
      height: height <= 0 ? 1000 : height,
      isSample: readBool(m['isSample']) ?? false,
      // A missing/unknown visibility is treated as private: the rules already
      // only let the owner read it, so the UI must not claim it is public.
      visibility: readText(m['visibility']) ?? 'private',
      saveCount: readInt(m['saveCount']) ?? 0,
      viewCount: readInt(m['viewCount']) ?? 0,
      createdAt: readDate(m['createdAt']) ?? DateTime.now(),
    );
  }
}
