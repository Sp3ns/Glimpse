import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/core/utils/username_rules.dart';
import 'package:glimpse/core/utils/validators.dart';

void main() {
  group('IGN change cooldown', () {
    test('the first change is always allowed', () {
      expect(canChangeUsername(null), isTrue);
      expect(usernameChangeRemaining(null), Duration.zero);
      expect(usernameChangeAvailableAt(null), isNull);
    });

    test('a change is blocked until 14 days have passed', () {
      final now = DateTime(2026, 12, 11, 12);
      final changed = now.subtract(const Duration(days: 13, hours: 20));
      expect(canChangeUsername(changed, now: now), isFalse);
      expect(usernameChangeRemaining(changed, now: now), const Duration(hours: 4));
      expect(usernameChangeAvailableAt(changed), changed.add(kUsernameChangeCooldown));
      expect(canChangeUsername(changed, now: now.add(const Duration(hours: 4))), isTrue);
      expect(canChangeUsername(changed, now: now.add(const Duration(days: 3))), isTrue);
    });

    test('countdown never goes negative', () {
      final changed = DateTime.now().subtract(const Duration(days: 30));
      expect(usernameChangeRemaining(changed), Duration.zero);
      expect(canChangeUsername(changed), isTrue);
    });

    test('human readable countdown', () {
      expect(formatUsernameCooldown(Duration.zero), 'available now');
      expect(formatUsernameCooldown(const Duration(days: 13, hours: 4)), '13 days and 4 hours');
      expect(formatUsernameCooldown(const Duration(days: 1, hours: 1)), '1 day and 1 hour');
      expect(formatUsernameCooldown(const Duration(hours: 2, minutes: 5)), '2 hours and 5 min');
      expect(formatUsernameCooldown(const Duration(minutes: 12)), '12 min');
    });
  });

  group('username input', () {
    test('format accepts 3-20 letters, digits, _ and .', () {
      expect(Validators.username('mia_1'), isNull);
      expect(Validators.username('a.b_c'), isNull);
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('has space'), isNotNull);
      expect(Validators.username('emoji😀'), isNotNull);
      expect(Validators.username('a' * 21), isNotNull);
    });

    test('normalization drops @ and surrounding spaces', () {
      expect(normalizeUsernameInput('  @Mia_Travels '), 'Mia_Travels');
      expect(normalizeUsernameInput('@@leo'), 'leo');
      expect(normalizeUsernameInput('plain'), 'plain');
    });
  });
}
