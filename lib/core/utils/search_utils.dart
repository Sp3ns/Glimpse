const int kMaxPrefix = 15;

List<String> tokenize(String input) => input
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((t) => t.isNotEmpty)
    .toList();

/// Keywords stored on each post: every word prefix (2..15 chars) of the title,
/// category and creator username, so partial words match with array-contains.
List<String> buildSearchKeywords({
  required String title,
  required String category,
  required String username,
}) {
  final out = <String>{};
  void addWord(String w) {
    if (w.isEmpty) return;
    final max = w.length < kMaxPrefix ? w.length : kMaxPrefix;
    if (max < 2) {
      out.add(w);
      return;
    }
    for (var i = 2; i <= max; i++) {
      out.add(w.substring(0, i));
    }
  }

  for (final t in tokenize('$title $category $username')) {
    addWord(t);
  }
  addWord(username.toLowerCase());
  return out.toList();
}

String normalizeTerm(String t) => t.length > kMaxPrefix ? t.substring(0, kMaxPrefix) : t;

/// Lowercases, trims and drops a leading '@' so "@Mia" finds the username "mia".
String normalizeUserQuery(String q) => q.trim().replaceFirst(RegExp(r'^@+'), '').trim().toLowerCase();
