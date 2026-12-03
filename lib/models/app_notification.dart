import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  const AppNotification({
    required this.id, required this.type, required this.title, required this.body,
    this.postId, this.fromUid, this.read = false, required this.createdAt,
  });
  final String id, type, title, body;
  final String? postId, fromUid;
  final bool read;
  final DateTime createdAt;

  factory AppNotification.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final pid = m['postId'] as String?;
    final from = m['fromUid'] as String?;
    return AppNotification(
      id: d.id,
      type: m['type'] as String? ?? '',
      title: m['title'] as String? ?? '',
      body: m['body'] as String? ?? '',
      postId: (pid == null || pid.isEmpty) ? null : pid,
      fromUid: (from == null || from.isEmpty) ? null : from,
      read: m['read'] as bool? ?? false,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
