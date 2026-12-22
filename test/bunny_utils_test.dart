import 'package:flutter_test/flutter_test.dart';
import 'package:snap_recipe/core/utils/bunny_utils.dart';

void main() {
  group('parseBunnyVideoId', () {
    const validGuid = '12345678-abcd-1234-abcd-123456789abc';

    test('extracts ID from bare GUID', () {
      expect(parseBunnyVideoId(validGuid), equals(validGuid));
      expect(parseBunnyVideoId('  $validGuid  '), equals(validGuid));
    });

    test('extracts ID from HLS .m3u8 link', () {
      final url = 'https://vz-30c5cc09-a0a.b-cdn.net/$validGuid/playlist.m3u8';
      expect(parseBunnyVideoId(url), equals(validGuid));
    });

    test('extracts ID from thumbnail .jpg link', () {
      final url = 'https://vz-30c5cc09-a0a.b-cdn.net/$validGuid/thumbnail.jpg';
      expect(parseBunnyVideoId(url), equals(validGuid));
    });

    test('extracts ID from iframe embed link', () {
      final url = 'https://iframe.mediadelivery.net/embed/12345/$validGuid';
      expect(parseBunnyVideoId(url), equals(validGuid));
    });

    test('extracts ID from iframe play link', () {
      final url = 'https://iframe.mediadelivery.net/play/99999/$validGuid?autoplay=true';
      expect(parseBunnyVideoId(url), equals(validGuid));
    });

    test('extracts ID from player.mediadelivery.net link', () {
      final url = 'https://player.mediadelivery.net/lib-777/$validGuid';
      expect(parseBunnyVideoId(url), equals(validGuid));
    });

    test('returns null for empty or invalid inputs', () {
      expect(parseBunnyVideoId(''), isNull);
      expect(parseBunnyVideoId('   '), isNull);
      expect(parseBunnyVideoId('invalid-guid-string'), isNull);
      expect(parseBunnyVideoId('https://youtube.com/watch?v=12345'), isNull);
    });
  });
}
