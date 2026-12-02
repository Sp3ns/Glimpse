import 'dart:math';
import '../models/activity.dart';
import '../models/app_user.dart';
import '../models/post.dart';
import '../repositories/activity_repository.dart';
import '../repositories/collection_repository.dart';
import '../repositories/post_repository.dart';

class ScoredPost {
  const ScoredPost(this.post, this.score, this.reason);
  final Post post;
  final double score;
  final String reason;
}

class RecResult {
  const RecResult(this.items, this.personalized);
  final List<ScoredPost> items;
  final bool personalized;
}

/// Pure, testable content-based ranking.
class RecommendationEngine {
  static const double wInterest = 0.35, wSaved = 0.25, wRecent = 0.20, wPop = 0.15, wFresh = 0.05;

  static RecResult rank({
    required List<Post> candidates,
    required Set<String> interests,
    required Activity activity,
    required String uid,
    Set<String> excludeIds = const {},
    DateTime? now,
    int limit = 12,
  }) {
    final t = now ?? DateTime.now();
    final pool = <String, Post>{};
    for (final p in candidates) {
      if (p.ownerId == uid || excludeIds.contains(p.id)) continue;
      pool[p.id] = p;
    }

    final saved = {for (final e in activity.saved.entries) if (e.value > 0) e.key: e.value.toDouble()};
    final maxSaved = saved.values.fold<double>(0, max);

    final recent = <String, double>{};
    activity.viewed.forEach((cat, n) {
      final at = activity.viewedAt[cat];
      final days = at == null ? 30.0 : t.difference(at).inMinutes / 1440.0;
      recent[cat] = n * exp(-max(0, days) / 7);
    });
    final maxRecent = recent.values.fold<double>(0, max);

    double pop(Post p) => p.saveCount * 3 + p.viewCount * 0.5;
    final maxPop = pool.values.fold<double>(0, (m, p) => max(m, pop(p)));
    final personalized = interests.isNotEmpty || maxSaved > 0 || maxRecent > 0;

    final scored = <ScoredPost>[];
    for (final p in pool.values) {
      final popN = maxPop > 0 ? log(1 + pop(p)) / log(1 + maxPop) : 0.0;
      final ageDays = max(0, t.difference(p.createdAt).inHours / 24.0);
      final fresh = exp(-ageDays / 30);
      if (!personalized) {
        scored.add(ScoredPost(p, 0.6 * popN + 0.4 * fresh, 'Popular on Glimpse'));
        continue;
      }
      final i = interests.contains(p.category) ? 1.0 : 0.0;
      final s = maxSaved > 0 ? (saved[p.category] ?? 0) / maxSaved : 0.0;
      final r = maxRecent > 0 ? (recent[p.category] ?? 0) / maxRecent : 0.0;
      final contrib = <String, double>{
        'Because you like ${p.category}': wInterest * i,
        'Similar to what you saved': wSaved * s,
        'Based on what you viewed': wRecent * r,
        'Popular on Glimpse': wPop * popN + wFresh * fresh,
      };
      final reason = contrib.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      scored.add(ScoredPost(p, contrib.values.fold(0.0, (a, b) => a + b), reason));
    }

    scored.sort((a, b) {
      final c = b.score.compareTo(a.score);
      if (c != 0) return c;
      final d = b.post.createdAt.compareTo(a.post.createdAt);
      return d != 0 ? d : a.post.id.compareTo(b.post.id);
    });

    // Diversity: each already-picked item from the same category multiplies the score by 0.9.
    final picked = <ScoredPost>[];
    final counts = <String, int>{};
    final remaining = [...scored];
    while (picked.length < limit && remaining.isNotEmpty) {
      var bestIdx = 0;
      var bestVal = -1.0;
      for (var k = 0; k < remaining.length; k++) {
        final c = remaining[k];
        final adj = c.score * pow(0.9, counts[c.post.category] ?? 0);
        if (adj > bestVal) {
          bestVal = adj;
          bestIdx = k;
        }
      }
      final c = remaining.removeAt(bestIdx);
      counts[c.post.category] = (counts[c.post.category] ?? 0) + 1;
      picked.add(c);
    }
    return RecResult(picked, personalized);
  }
}

class RecommendationService {
  RecommendationService({required this.posts, required this.activity, required this.collections});
  final PostRepository posts;
  final ActivityRepository activity;
  final CollectionRepository collections;

  Future<RecResult> forUser(AppUser user, {int limit = 12}) async {
    final latestF = posts.fetchPublic(limit: 80);
    final topF = posts.fetchTopPublic(limit: 60);
    final actF = activity.get(user.uid);
    final savedF = collections.fetchSavedRefs(user.uid);
    final latest = await latestF;
    final top = await topF;
    final act = await actF;
    final saved = await savedF;
    return RecommendationEngine.rank(
      candidates: [...latest.posts, ...top],
      interests: user.interests.toSet(),
      activity: act,
      uid: user.uid,
      excludeIds: saved.map((s) => s.postId).toSet(),
      limit: limit,
    );
  }
}
