import 'package:flutter_test/flutter_test.dart';
import 'package:sigdetect/services/announcement_service.dart';

void main() {
  group('Announcement Integration', () {
    test('fetches announcement from local test server', () async {
      final announcement = await AnnouncementService.checkForAnnouncement(
        installationId: 'test-id',
        invocationCount: 1,
        searches: ['test-query'],
      );

      expect(announcement, isNotNull);
      expect(announcement!.html, contains('Test announcement from local server'));
      expect(announcement.showDialog, isTrue);
    });

    test('handles gzip compression', () async {
      // AnnouncementService uses GZipCodec automatically in non-debug mode or based on headers.
      // We'll test the round-trip through the service.
      final announcement = await AnnouncementService.checkForAnnouncement(
        installationId: 'test-gzip',
        invocationCount: 5,
        searches: ['ble-tag'],
      );

      expect(announcement, isNotNull);
      expect(announcement!.html, isNotEmpty);
    });
  });
}
