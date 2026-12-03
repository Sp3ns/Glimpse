/// Only PUBLIC values live here. The Cloudinary API secret must never be added to the app.
///
/// This build targets the FREE Firebase (Spark) plan: there is no Cloud Functions backend.
/// Uploads use an UNSIGNED Cloudinary upload preset, so the preset must exist in your Cloudinary console
/// (Settings > Upload > Upload presets > Add: name `glimpse`, signing mode "Unsigned").
class AppConfig {
  static const String cloudName = 'e8tsvraj';
  static const String uploadPreset = 'glimpse';
  static const String postsFolder = 'glimpse/posts';
  static const String avatarsFolder = 'glimpse/avatars';
  static const int maxUploadBytes = 10 * 1024 * 1024;
  static const String officialUid = 'glimpse_official';

  /// Email/password accounts must confirm their address (Firebase's verification link) before using the app.
  /// Google accounts are already verified. Set to false to skip the check while testing.
  static const bool requireEmailVerification = true;
}
