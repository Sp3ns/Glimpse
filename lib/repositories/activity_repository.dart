import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/activity.dart';

class ActivityRepository {
  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid).collection('meta').doc('activity');

  Future<Activity> get(String uid) async {
    final m = (await _doc(uid).get()).data();
    if (m == null) return Activity.empty;
    Map<String, int> ints(dynamic x) =>
        ((x as Map?) ?? {}).map((k, v) => MapEntry(k as String, (v as num).toInt()));
    final at = <String, DateTime>{};
    ((m['viewedAt'] as Map?) ?? {}).forEach((k, v) {
      if (v is Timestamp) at[k as String] = v.toDate();
    });
    return Activity(viewed: ints(m['viewed']), saved: ints(m['saved']), viewedAt: at);
  }

  Future<void> recordView(String uid, String category) => _doc(uid).set({
        'viewed': {category: FieldValue.increment(1)},
        'viewedAt': {category: FieldValue.serverTimestamp()},
      }, SetOptions(merge: true));

  Future<void> recordSave(String uid, String category, int delta) => _doc(uid).set({
        'saved': {category: FieldValue.increment(delta)},
      }, SetOptions(merge: true));
}
