import 'package:flutter_test/flutter_test.dart';
import 'package:glimpse/core/utils/image_validation.dart';
import 'package:glimpse/core/utils/search_utils.dart';

void main() {
  const max = 10 * 1024 * 1024;

  group('ImageValidation', () {
    test('accepts common photo types by file name', () {
      for (final n in ['a.jpg', 'a.JPEG', 'photo.png', 'x.webp']) {
        expect(ImageValidation.validate(name: n, sizeBytes: 1000, maxBytes: max), isNull, reason: n);
      }
    });

    test('Web case: blob names without extension fall back to the mime type', () {
      expect(ImageValidation.extensionOf('f3a1-uuid', 'image/png'), 'png');
      expect(ImageValidation.validate(name: 'f3a1-uuid', mimeType: 'image/jpeg', sizeBytes: 5000, maxBytes: max), isNull);
    });

    test('rejects unknown types, empty and oversized files', () {
      expect(ImageValidation.validate(name: 'doc.pdf', sizeBytes: 10, maxBytes: max), isNotNull);
      expect(ImageValidation.validate(name: 'noext', sizeBytes: 10, maxBytes: max), isNotNull);
      expect(ImageValidation.validate(name: 'a.jpg', sizeBytes: 0, maxBytes: max), isNotNull);
      expect(ImageValidation.validate(name: 'a.jpg', sizeBytes: max + 1, maxBytes: max), contains('10 MB'));
    });

    test('HEIC is allowed on Android but not in the browser', () {
      expect(ImageValidation.validate(name: 'a.heic', sizeBytes: 10, maxBytes: max), isNull);
      expect(ImageValidation.validate(name: 'a.heic', sizeBytes: 10, maxBytes: max, allowHeic: false), isNotNull);
    });
  });

  group('normalizeUserQuery', () {
    test('strips @ and case so usernames and IGNs match', () {
      expect(normalizeUserQuery('  @Mia_Travels '), 'mia_travels');
      expect(normalizeUserQuery('LEO'), 'leo');
      expect(normalizeUserQuery('@'), '');
    });
  });
}
