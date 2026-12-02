import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/core/utils/search_utils.dart';
import 'package:glimpse/models/activity.dart';
import 'package:glimpse/models/post.dart';
import 'package:glimpse/services/recommendation_service.dart';

Post p(String id, String cat, {String owner = 'other', int saves = 0, int views = 0, int ageHours = 24}) => Post(
      id: id, ownerId: owner, ownerUsername: owner, title: '$cat $id', category: cat,
      imageUrl: 'https://example.com/$id.jpg', saveCount: saves, viewCount: views,
      createdAt: DateTime.now().subtract(Duration(hours: ageHours)),
    );

void main() {
  test('keywords include prefixes of title, category and username', () {
    final k = buildSearchKeywords(title: 'Sunset Beach', category: 'Travel', username: 'john_doe');
    expect(k, containsAll(['su', 'sunset', 'tra', 'travel', 'john', 'doe', 'john_doe', 'be']));
  });

  final pool = [
    for (var i = 0; i < 6; i++) p('f$i', 'Food', saves: i, views: 10 * i, ageHours: 5 + i),
    for (var i = 0; i < 6; i++) p('t$i', 'Travel', saves: i, views: 10 * i, ageHours: 5 + i),
    for (var i = 0; i < 6; i++) p('a$i', 'Art', saves: i, views: 10 * i, ageHours: 5 + i),
  ];

  test('recommendations differ per account interests', () {
    final foodie = RecommendationEngine.rank(candidates: pool, interests: {'Food'}, activity: Activity.empty, uid: 'u1', limit: 3);
    final traveller = RecommendationEngine.rank(candidates: pool, interests: {'Travel'}, activity: Activity.empty, uid: 'u2', limit: 3);
    expect(foodie.personalized, isTrue);
    expect(foodie.items.first.post.category, 'Food');
    expect(traveller.items.first.post.category, 'Travel');
  });

  test('saves and recent views shift recommendations', () {
    final act = Activity(saved: {'Art': 5}, viewed: {'Art': 4}, viewedAt: {'Art': DateTime.now()});
    final r = RecommendationEngine.rank(candidates: pool, interests: {}, activity: act, uid: 'u3', limit: 3);
    expect(r.items.first.post.category, 'Art');
  });

  test('cold start falls back to popular/recent; own and saved posts are excluded', () {
    final r = RecommendationEngine.rank(
      candidates: [...pool, p('mine', 'Food', owner: 'u4', saves: 99, views: 999)],
      interests: {}, activity: Activity.empty, uid: 'u4', excludeIds: {'t5'}, limit: 20);
    expect(r.personalized, isFalse);
    expect(r.items.any((e) => e.post.id == 'mine'), isFalse);
    expect(r.items.any((e) => e.post.id == 't5'), isFalse);
  });
}
