/// Only PUBLIC values live here. The Cloudinary API secret must never be added to the app.
class AppConfig {
  static const String cloudName = 'e8tsvraj';
  static const String uploadPreset = 'glimpse';
  static const String postsFolder = 'glimpse/posts';
  static const String avatarsFolder = 'glimpse/avatars';
  static const int maxUploadBytes = 10 * 1024 * 1024;
  static const String officialUid = 'glimpse_official';
}
