import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/core/utils/feed_pager.dart';
import 'package:glimpse/models/post.dart';

Post post(String id, String owner, int minutesAgo, {String visibility = 'public'}) => Post(
      id: id, ownerId: owner, ownerUsername: owner, title: 'T $id', category: 'Art',
      imageUrl: 'https://example.com/$id.jpg', visibility: visibility,
      createdAt: DateTime(2026, 12, 1, 12).subtract(Duration(minutes: minutesAgo)),
    );

/// In-memory stand-in for Firestore: filters by owners + public, newest first, cursor = index.
ChunkFetcher fakeFetcher(List<Post> all) => (owners, cursor, limit) async {
      final rows = all.where((p) => owners.contains(p.ownerId) && p.isPublic).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final start = (cursor as int?) ?? 0;
      final page = rows.skip(start).take(limit).toList();
      return ChunkPage(page, start + page.length, page.length == limit);
    };

void main() {
  test('merges creators newest-first across pages with no duplicates or gaps', () async {
    final all = [for (var i = 0; i < 25; i++) post('a$i', 'alice', i * 10 + 1), for (var i = 0; i < 25; i++) post('b$i', 'bob', i * 10 + 5)];
    final pager = FollowingFeedPager(followedIds: ['alice', 'bob'], fetch: fakeFetcher(all));
    final got = <Post>[];
    while (pager.hasMore) {
      final page = await pager.nextPage(7);
      if (page.isEmpty) break;
      got.addAll(page);
    }
    final expected = [...all]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    expect(got.map((p) => p.id).toList(), expected.map((p) => p.id).toList());
    expect(got.map((p) => p.id).toSet().length, got.length);
  });

  test('private posts never appear (following does not grant access)', () async {
    final all = [post('pub', 'alice', 5), post('priv', 'alice', 1, visibility: 'private'), post('pub2', 'bob', 3)];
    final pager = FollowingFeedPager(followedIds: ['alice', 'bob'], fetch: fakeFetcher(all));
    final page = await pager.nextPage(10);
    expect(page.map((p) => p.id), ['pub2', 'pub']);
  });

  test('posts from accounts that are not followed are excluded', () async {
    final all = [post('x', 'stranger', 1), post('a', 'alice', 2)];
    final pager = FollowingFeedPager(followedIds: ['alice'], fetch: fakeFetcher(all));
    expect((await pager.nextPage(10)).map((p) => p.id), ['a']);
  });

  test('more than 30 followed accounts are split into several groups and still ordered', () async {
    final ids = [for (var i = 0; i < 65; i++) 'user$i'];
    final all = [for (var i = 0; i < 65; i++) post('p$i', 'user$i', i + 1)];
    final pager = FollowingFeedPager(followedIds: ids, fetch: fakeFetcher(all));
    final first = await pager.nextPage(20);
    expect(first.map((p) => p.id).toList(), [for (var i = 0; i < 20; i++) 'p$i']);
    final rest = <Post>[];
    while (pager.hasMore) {
      final page = await pager.nextPage(20);
      if (page.isEmpty) break;
      rest.addAll(page);
    }
    expect(first.length + rest.length, 65);
  });

  test('empty follow list gives an empty feed and no more pages', () async {
    final pager = FollowingFeedPager(followedIds: const [], fetch: fakeFetcher(const []));
    expect(pager.hasMore, isFalse);
    expect(await pager.nextPage(10), isEmpty);
  });
}
