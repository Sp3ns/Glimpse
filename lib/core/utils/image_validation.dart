/// Pure, platform-independent image checks (works on Web and Android: relies on the file *name* and
/// mime type, never on a file path, because Web has no real paths).
class ImageValidation {
  static const List<String> allowedExtensions = ['jpg', 'jpeg', 'png', 'webp', 'heic'];

  static const Map<String, String> _mimeToExt = {
    'image/jpeg': 'jpg',
    'image/jpg': 'jpg',
    'image/png': 'png',
    'image/webp': 'webp',
    'image/heic': 'heic',
  };

  /// Returns the lowercase extension from [name], falling back to [mimeType]. Empty if unknown.
  static String extensionOf(String name, [String? mimeType]) {
    final dot = name.lastIndexOf('.');
    if (dot != -1 && dot < name.length - 1) {
      final ext = name.substring(dot + 1).toLowerCase();
      if (RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)) return ext;
    }
    return _mimeToExt[(mimeType ?? '').toLowerCase()] ?? '';
  }

  /// Returns a user-facing error message, or null when the image is acceptable.
  /// [allowHeic] should be false on Web, where browsers cannot preview HEIC.
  static String? validate({
    required String name,
    String? mimeType,
    required int sizeBytes,
    required int maxBytes,
    bool allowHeic = true,
  }) {
    final ext = extensionOf(name, mimeType);
    if (ext == 'heic' && !allowHeic) {
      return 'HEIC photos can\'t be previewed in a browser. Use JPG, PNG or WEBP.';
    }
    if (!allowedExtensions.contains(ext)) {
      return 'Unsupported file type. Use JPG, PNG, WEBP or HEIC.';
    }
    if (sizeBytes <= 0) return 'That file is empty.';
    if (sizeBytes > maxBytes) {
      final mb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
      return 'Image is larger than $mb MB. Choose a smaller one.';
    }
    return null;
  }
}
