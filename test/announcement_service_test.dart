import 'package:flutter_test/flutter_test.dart';
import 'package:sigdetect/services/announcement_service.dart';
import 'package:sigdetect/models/announcement.dart';

void main() {
  group('AnnouncementService', () {
    test('generateInstallId creates valid UUID v4', () {
      final id = AnnouncementService.generateInstallId();

      // Format: xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx
      expect(id, matches(RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      )));
    });

    test('generateInstallId creates unique IDs', () {
      final id1 = AnnouncementService.generateInstallId();
      final id2 = AnnouncementService.generateInstallId();

      expect(id1, isNot(id2));
    });

    test('Announcement.fromJson parses valid response', () {
      final json = {
        'html': '<p>Test announcement</p>',
        'show_dialog': true,
      };

      final announcement = Announcement.fromJson(json);

      expect(announcement.html, '<p>Test announcement</p>');
      expect(announcement.showDialog, true);
    });

    test('Announcement.fromJson handles missing fields', () {
      final json = <String, dynamic>{};

      final announcement = Announcement.fromJson(json);

      expect(announcement.html, '');
      expect(announcement.showDialog, false);
    });

    test('Announcement.fromJson handles null values', () {
      final json = {
        'html': null,
        'show_dialog': null,
      };

      final announcement = Announcement.fromJson(json);

      expect(announcement.html, '');
      expect(announcement.showDialog, false);
    });
  });
}
