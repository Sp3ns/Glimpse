import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/utils/firestore_parse.dart';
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
    this.needsRepair = false,
  });

  final String uid, username, displayName, bio, photoUrl, photoPublicId;
  final List<String> interests;
  final bool onboarded, pushEnabled, notifyOnSave, notifyOnFollow, defaultPrivate, searchable;
  final DateTime? createdAt;

  /// Last successful IGN change. Null means the user never changed it.
  final DateTime? usernameChangedAt;

  /// True when the stored document is missing fields that newer versions always
  /// write (a legacy or interrupted sign-up). The owner's client repairs it once.
  final bool needsRepair;

  /// A name that is always safe to show: the display name, else the IGN, else a neutral label.
  String get name {
    final dn = displayName.trim();
    if (dn.isNotEmpty) return dn;
    return username.trim().isEmpty ? 'Glimpse creator' : username.trim();
  }

  /// `@username`, or an empty string when the account has no IGN.
  String get handle => username.trim().isEmpty ? '' : '@${username.trim()}';

  DateTime? get nextUsernameChangeAt => usernameChangeAvailableAt(usernameChangedAt);
  Duration get usernameCooldownRemaining => usernameChangeRemaining(usernameChangedAt);
  bool get canChangeUsernameNow => canChangeUsername(usernameChangedAt);

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      AppUser.fromMap(d.id, d.data() ?? const {});

  /// Tolerant parser: older accounts may miss fields (or store them with a
  /// different name/type), and one malformed value must never break a profile.
  factory AppUser.fromMap(String uid, Map<String, dynamic> m) {
    final settings = readMap(m['settings']);
    final username = readFirstText([m['username'], m['usernameLower']]) ?? '';
    final rawDisplayName = readFirstText([m['displayName'], m['display_name'], m['name']]);
    final displayName = rawDisplayName ?? username;
    final settingsComplete = settings.isNotEmpty &&
        const ['pushEnabled', 'notifyOnSave', 'notifyOnFollow', 'defaultPrivate', 'searchable']
            .every((k) => settings[k] is bool);
    return AppUser(
      uid: uid,
      username: username,
      displayName: displayName,
      bio: readText(m['bio']) ?? '',
      photoUrl: readFirstText([m['photoUrl'], m['photoURL'], m['avatarUrl'], m['avatar']]) ?? '',
      photoPublicId: readText(m['photoPublicId']) ?? '',
      interests: readStringList(m['interests']),
      onboarded: readBool(m['onboarded']) ?? false,
      pushEnabled: readBool(settings['pushEnabled']) ?? true,
      notifyOnSave: readBool(settings['notifyOnSave']) ?? true,
      notifyOnFollow: readBool(settings['notifyOnFollow']) ?? true,
      defaultPrivate: readBool(settings['defaultPrivate']) ?? false,
      searchable: readBool(settings['searchable']) ?? true,
      createdAt: readDate(m['createdAt']),
      usernameChangedAt: readDate(m['usernameChangedAt']),
      needsRepair: username.isEmpty ||
          rawDisplayName == null ||
          readText(m['usernameLower']) != username.toLowerCase() ||
          readText(m['displayNameLower']) != displayName.toLowerCase() ||
          m['bio'] is! String ||
          m['photoUrl'] is! String ||
          m['photoPublicId'] is! String ||
          m['interests'] is! List ||
          !settingsComplete,
    );
  }
}
