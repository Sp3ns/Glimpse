import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/app_notification.dart';

class NotificationRepository {
  final _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> _col(String uid) =>
      _db.collection('users').doc(uid).collection('notifications');

  Stream<List<AppNotification>> watch(String uid) => _col(uid)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(AppNotification.fromDoc).toList());

  Future<void> markRead(String uid, String id) => _col(uid).doc(id).update({'read': true});

  Future<void> markAllRead(String uid) async {
    final s = await _col(uid).where('read', isEqualTo: false).get();
    // Firestore allows at most 500 writes per batch.
    for (var i = 0; i < s.docs.length; i += 400) {
      final b = _db.batch();
      for (final d in s.docs.skip(i).take(400)) {
        b.update(d.reference, {'read': true});
      }
      await b.commit();
    }
  }

  Future<void> delete(String uid, String id) => _col(uid).doc(id).delete();

  /// Reference to a notification that [fromUid] sends to [toUid]. The id is deterministic
  /// (`follow_<uid>` / `save_<uid>_<postId>`), so repeating an action refreshes ONE notification instead
  /// of piling up duplicates. The sender may only overwrite or delete their own notification (see the rules).
  DocumentReference<Map<String, dynamic>> ref(String toUid, String id) => _col(toUid).doc(id);

  static Map<String, Object?> payload({
    required String fromUid,
    required String type,
    required String title,
    required String body,
    String postId = '',
  }) =>
      {
        'type': type,
        'title': title,
        'body': body,
        'postId': postId,
        'fromUid': fromUid,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
