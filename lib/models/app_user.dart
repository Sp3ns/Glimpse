import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/username_rules.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.username,
    required this.displayName,
    this.bio = '',
    this.photoUrl = '',
    this.photoPublicId = '',
    this.interests = const [],
    this.onboarded = false,
    this.pushEnabled = true,
    this.notifyOnSave = true,
    this.notifyOnFollow = true,
    this.defaultPrivate = false,
    this.searchable = true,
    this.createdAt,
    this.usernameChangedAt,
  });

  final String uid, username, displayName, bio, photoUrl, photoPublicId;
  final List<String> interests;
  final bool onboarded, pushEnabled, notifyOnSave, notifyOnFollow, defaultPrivate, searchable;
  final DateTime? createdAt;

  /// Last successful IGN change. Null means the user never changed it.
  final DateTime? usernameChangedAt;

  DateTime? get nextUsernameChangeAt => usernameChangeAvailableAt(usernameChangedAt);
  Duration get usernameCooldownRemaining => usernameChangeRemaining(usernameChangedAt);
  bool get canChangeUsernameNow => canChangeUsername(usernameChangedAt);

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final s = (m['settings'] as Map?)?.cast<String, dynamic>() ?? {};
    return AppUser(
      uid: d.id,
      username: m['username'] as String? ?? '',
      displayName: m['displayName'] as String? ?? '',
      bio: m['bio'] as String? ?? '',
      photoUrl: m['photoUrl'] as String? ?? '',
      photoPublicId: m['photoPublicId'] as String? ?? '',
      interests: List<String>.from(m['interests'] as List? ?? const []),
      onboarded: m['onboarded'] as bool? ?? false,
      pushEnabled: s['pushEnabled'] as bool? ?? true,
      notifyOnSave: s['notifyOnSave'] as bool? ?? true,
      notifyOnFollow: s['notifyOnFollow'] as bool? ?? true,
      defaultPrivate: s['defaultPrivate'] as bool? ?? false,
      searchable: s['searchable'] as bool? ?? true,
      createdAt: (m['createdAt'] as Timestamp?)?.toDate(),
      usernameChangedAt: (m['usernameChangedAt'] as Timestamp?)?.toDate(),
    );
  }
}
