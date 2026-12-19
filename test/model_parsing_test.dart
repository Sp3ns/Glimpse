import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/models/app_user.dart';
import 'package:glimpse/models/post.dart';

void main() {
  group('AppUser.fromMap', () {
    test('a complete profile needs no repair', () {
      final u = AppUser.fromMap('u1', {
        'username': 'mia',
        'usernameLower': 'mia',
        'displayName': 'Mia Santos',
        'displayNameLower': 'mia santos',
        'bio': 'hello',
        'photoUrl': 'https://example.com/a.jpg',
        'photoPublicId': 'a',
        'interests': ['Travel'],
        'onboarded': true,
        'settings': {
          'pushEnabled': true,
          'notifyOnSave': true,
          'notifyOnFollow': true,
          'defaultPrivate': false,
          'searchable': true,
        },
      });
      expect(u.name, 'Mia Santos');
      expect(u.handle, '@mia');
      expect(u.needsRepair, isFalse);
    });

    test('a legacy profile with only a username still renders a name', () {
      final u = AppUser.fromMap('u2', {'username': 'OldUser'});
      expect(u.username, 'OldUser');
      expect(u.displayName, 'OldUser');
      expect(u.name, 'OldUser');
      expect(u.handle, '@OldUser');
      expect(u.photoUrl, '');
      expect(u.searchable, isTrue);
      expect(u.needsRepair, isTrue);
    });

    test('legacy field aliases are mapped', () {
      final u = AppUser.fromMap('u3', {
        'usernameLower': 'zo',
        'name': 'Zoe',
        'photoURL': 'https://example.com/z.jpg',
        'about': 'hi',
      });
      expect(u.username, 'zo');
      expect(u.displayName, 'Zoe');
      expect(u.photoUrl, 'https://example.com/z.jpg');
    });

    test('wrong field types never throw', () {
      final u = AppUser.fromMap('u4', {
        'username': 'kai',
        'displayName': 42,
        'bio': 7,
        'photoUrl': ['x'],
        'interests': 'Travel',
        'settings': 'nope',
        'createdAt': '2024-01-02T03:04:05Z',
        'usernameChangedAt': 1700000000000,
      });
      expect(u.displayName, 'kai');
      expect(u.bio, '');
      expect(u.photoUrl, '');
      expect(u.interests, isEmpty);
      expect(u.createdAt, DateTime.parse('2024-01-02T03:04:05Z'));
      expect(u.usernameChangedAt, isNotNull);
      expect(u.needsRepair, isTrue);
    });

    test('interests drop non-string entries', () {
      final u = AppUser.fromMap('u5', {
        'username': 'ava',
        'interests': ['Art', null, 3, 'Food'],
      });
      expect(u.interests, ['Art', 'Food']);
    });
  });

  group('Post.fromMap', () {
    test('missing fields fall back instead of throwing', () {
      final p = Post.fromMap('p1', {});
      expect(p.id, 'p1');
      expect(p.title, '');
      expect(p.ownerUsername, '');
      expect(p.ownerHandle, '');
      // A missing visibility is treated as private (the rules only allow the owner to read it).
      expect(p.visibility, 'private');
      expect(p.width, 1000);
      expect(p.height, 1000);
      expect(p.saveCount, 0);
    });

    test('wrong counter and dimension types are normalised', () {
      final p = Post.fromMap('p2', {
        'ownerId': 'u1',
        'ownerUsername': 'mia',
        'title': 'Sunset',
        'width': '800',
        'height': 0,
        'saveCount': '3',
        'viewCount': 2.9,
        'createdAt': '2024-05-06T07:08:09Z',
      });
      expect(p.ownerHandle, '@mia');
      expect(p.width, 800);
      expect(p.height, 1000);
      expect(p.saveCount, 3);
      expect(p.viewCount, 2);
      expect(p.createdAt, DateTime.parse('2024-05-06T07:08:09Z'));
    });
  });
}
