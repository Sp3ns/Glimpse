import 'package:flutter/material.dart';
import '../../core/app_keys.dart';
import '../detail/post_detail_screen.dart';
import '../profile/profile_screen.dart';

/// Opens what a notification is about: a new follower's profile, or the post that was saved.
/// Used for taps in the Notifications list and for taps on push notifications (foreground, background, cold start).
void openNotificationTarget({required String type, String? postId, String? fromUid, NavigatorState? navigator}) {
  final nav = navigator ?? navigatorKey.currentState;
  if (nav == null) return;
  if (type == 'follow' && fromUid != null && fromUid.isNotEmpty) {
    nav.push(MaterialPageRoute(builder: (_) => ProfileScreen(userId: fromUid)));
  } else if (postId != null && postId.isNotEmpty) {
    nav.push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: postId)));
  }
}
