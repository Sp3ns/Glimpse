import '../../models/post.dart';

class ChunkPage {
  const ChunkPage(this.posts, this.cursor, this.hasMore);
  final List<Post> posts;
  final Object? cursor;
  final bool hasMore;
}

/// Loads one page of posts for a group of creators (at most 30, a Firestore `whereIn` limit).
typedef ChunkFetcher = Future<ChunkPage> Function(List<String> ownerIds, Object? cursor, int limit);

class _Chunk {
  _Chunk(this.owners);
  final List<String> owners;
  Object? cursor;
  bool exhausted = false;
  final List<Post> buffer = [];
}

/// Chronological feed over any number of followed creators.
///
/// Firestore can only filter on 30 owners at a time, so the followed accounts are split into groups. Each group
/// is queried newest-first with its own cursor and the groups are merged by creation date. A group is topped up
/// until it holds at least one page (or has no more posts), which guarantees every page contains the newest
/// remaining posts overall. Pure Dart, so it is unit-tested without Firebase.
class FollowingFeedPager {
  FollowingFeedPager({required List<String> followedIds, required this.fetch, this.chunkSize = 30}) {
    final ids = followedIds.toSet().toList();
    for (var i = 0; i < ids.length; i += chunkSize) {
      _chunks.add(_Chunk(ids.sublist(i, i + chunkSize > ids.length ? ids.length : i + chunkSize)));
    }
  }

  final ChunkFetcher fetch;
  final int chunkSize;
  final List<_Chunk> _chunks = [];

  bool get hasMore => _chunks.any((c) => !c.exhausted || c.buffer.isNotEmpty);

  Future<List<Post>> nextPage(int size) async {
    await Future.wait(_chunks.where((c) => !c.exhausted && c.buffer.length < size).map((c) => _fill(c, size)));
    final out = <Post>[];
    while (out.length < size) {
      _Chunk? best;
      for (final c in _chunks) {
        if (c.buffer.isEmpty) continue;
        if (best == null || _newer(c.buffer.first, best.buffer.first)) best = c;
      }
      if (best == null) break;
      out.add(best.buffer.removeAt(0));
    }
    return out;
  }

  Future<void> _fill(_Chunk c, int size) async {
    while (!c.exhausted && c.buffer.length < size) {
      final page = await fetch(c.owners, c.cursor, size);
      c.buffer.addAll(page.posts);
      c.cursor = page.cursor;
      if (!page.hasMore || page.posts.isEmpty) c.exhausted = true;
    }
  }

  static bool _newer(Post a, Post b) {
    final c = a.createdAt.compareTo(b.createdAt);
    return c != 0 ? c > 0 : a.id.compareTo(b.id) > 0;
  }
}
