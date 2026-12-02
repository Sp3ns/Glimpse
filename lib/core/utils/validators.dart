class Validators {
  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter your email address';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'Enter a valid email address';
    return null;
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Enter a password';
    if (v.length < 8) return 'Use at least 8 characters';
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'\d').hasMatch(v)) {
      return 'Include both letters and numbers';
    }
    return null;
  }

  static String? required(String? v, [String label = 'This field']) =>
      (v == null || v.isEmpty) ? '$label is required' : null;

  static String? username(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Choose a username';
    if (!RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(s)) {
      return '3-20 characters: letters, numbers, _ or .';
    }
    return null;
  }

  static String? displayName(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter your name';
    if (s.length > 50) return 'Keep it under 50 characters';
    return null;
  }

  static String? title(String? v) {
    final s = v?.trim() ?? '';
    if (s.length < 3) return 'Title must be at least 3 characters';
    if (s.length > 80) return 'Title must be 80 characters or fewer';
    return null;
  }

  static String? description(String? v) =>
      (v ?? '').trim().length > 500 ? 'Description must be 500 characters or fewer' : null;

  static String? bio(String? v) =>
      (v ?? '').trim().length > 160 ? 'Bio must be 160 characters or fewer' : null;

  static String? collectionName(String? v, {Iterable<String> existing = const [], String? current}) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return 'Enter a name';
    if (s.length > 40) return 'Keep it under 40 characters';
    final dup = existing.any((e) => e.toLowerCase() == s.toLowerCase() && e != current);
    if (dup) return 'You already have a collection with this name';
    return null;
  }
}
