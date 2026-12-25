import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigdetect/models/announcement.dart';
import 'package:sigdetect/services/announcement_service.dart';
import 'package:sigdetect/services/announcement_store.dart';
import 'package:sigdetect/state/announcement_controller.dart';

/// A service that answers with a fixed announcement and never opens a socket.
class _FixedService extends AnnouncementService {
  _FixedService(this.announcement) : super(baseUri: Uri.parse('https://example.test/site'));

  final Announcement? announcement;

  @override
  Future<Announcement?> fetch({String? newerThan, String? installToken}) async => announcement;
}

/// Conformance of the announcement client with ADR-001 (freeloadr).
///
/// The rules covered here are the ones a live server cannot show you: a
/// date-only `newer_than`, the analytics token in a header rather than in the
/// query string, the opt-in gate on the extended event fields, and the rule
/// that a new announcement shows even when its text repeats an old one.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the request', () {
    test('is the base URL plus the function path, with a date-only newer_than', () {
      final service = AnnouncementService(baseUri: Uri.parse('https://example.test/site'));

      // WHY route-agnostic: the base URL carries the route, the client
      // appends only the function path. An alias, a custom domain and a
      // staging host are all just a different base URL.
      expect(
        service.endpoint(newerThan: '2026-05-19').toString(),
        'https://example.test/site/fn/latest_announcement?newer_than=2026-05-19',
      );

      // A stored timestamp sorts after the same-day announcement it would
      // have to outrank, so it must never reach the wire.
      expect(
        service.endpoint(newerThan: '2026-05-19T02:55:26Z').queryParameters['newer_than'],
        '2026-05-19',
      );

      // No announcement seen yet: the parameter is omitted rather than filled
      // with today's date, or today's announcement would never surface.
      expect(service.endpoint().queryParameters, isEmpty);

      // The deprecated query-parameter form of the token is never emitted.
      expect(service.endpoint(newerThan: '2026-05-19').queryParameters.keys, ['newer_than']);
    });

    test('carries the analytics token in the header', () {
      final service = AnnouncementService(baseUri: Uri.parse('https://example.test/site'));
      final request = service.buildRequest(newerThan: '2026-05-19', installToken: 'token-value');
      expect(request.headers['X-Install-Token'], 'token-value');
      expect(request.uri.queryParameters.containsKey('t'), isFalse);
      expect(request.uri.queryParameters.keys, ['newer_than']);
    });
  });

  group('the install token', () {
    InstallAnalytics analytics({required bool optIn}) => InstallAnalytics(
          installId: '550e8400-e29b-41d4-a716-446655440000',
          platform: 'android',
          appVersion: '1.0.0',
          build: 120,
          optIn: optIn,
          osMajor: 34,
          locale: 'en-US',
          launchCount: 42,
          daysSinceInstall: 23,
          listCount: 7,
          taskCount: 124,
        );

    Map<String, dynamic> decode(String token) =>
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token))))
            as Map<String, dynamic>;

    test('is base64url of the canonical v1 event', () {
      final token = AnnouncementService.encodeInstallToken(analytics(optIn: true));

      expect(token, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
      expect(decode(token), {
        'v': 1,
        'install_id': '550e8400-e29b-41d4-a716-446655440000',
        'platform': 'android',
        'app_version': '1.0.0',
        'build': 120,
        'opt_in': true,
        'os_major': 34,
        'locale': 'en-US',
        'launch_count': 42,
        'days_since_install': 23,
        'list_count': 7,
        'task_count': 124,
      });
    });

    test('omits every extended field when the user has not consented', () {
      final event = decode(AnnouncementService.encodeInstallToken(analytics(optIn: false)));

      expect(event['opt_in'], isFalse);
      expect(event.keys, ['v', 'install_id', 'platform', 'app_version', 'build', 'opt_in']);
      // The values were supplied and still did not reach the wire.
      for (final gated in ['os_major', 'locale', 'launch_count', 'days_since_install', 'list_count', 'task_count']) {
        expect(event.containsKey(gated), isFalse);
      }
    });

    test('omits a field it has no value for, rather than sending null', () {
      final event = decode(AnnouncementService.encodeInstallToken(InstallAnalytics(
        installId: '550e8400-e29b-41d4-a716-446655440000',
        platform: 'android',
        appVersion: '1.0.0',
        build: 120,
        optIn: true,
        osMajor: 34,
        locale: null,
        launchCount: 42,
      )));

      expect(event.containsKey('locale'), isFalse);
      expect(event.values, isNot(contains(null)));
      expect(event['os_major'], 34);
      expect(event['launch_count'], 42);
    });
  });

  group('the stored protocol state', () {
    test('wipes a one-off announcement on dismissal and keeps a persistent one', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AnnouncementStore(await SharedPreferences.getInstance());

      store.storeAnnouncement(
        const Announcement(html: '<p>one-off</p>', date: '2026-05-19'),
      );
      store.dismiss();
      expect(store.cachedHtml, isNull);
      // The date survives the dismissal: it is what stops the server resending.
      expect(store.lastAnnouncementDate, '2026-05-19');

      store.storeAnnouncement(
        const Announcement(html: '<p>persistent</p>', date: '2026-05-20', persistent: true),
      );
      store.dismiss();
      expect(store.cachedHtml, '<p>persistent</p>');
      expect(store.cachedPersistent, isTrue);
    });

    test('mints a fresh install id per install and keeps it across launches', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AnnouncementStore(await SharedPreferences.getInstance());

      final first = store.installId;
      expect(first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));

      final reopened = AnnouncementStore(await SharedPreferences.getInstance());
      expect(reopened.installId, first);

      // A reinstall starts with empty storage, so it gets a different id.
      SharedPreferences.setMockInitialValues({});
      expect(AnnouncementStore(await SharedPreferences.getInstance()).installId, isNot(first));
    });
  });

  group('what the user has already seen', () {
    test('shows a new announcement even when its text repeats an old one', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AnnouncementController(
        service: _FixedService(const Announcement(html: '<p>same words</p>', date: '2026-05-20')),
      );
      await controller.init();

      expect(controller.pendingAnnouncement?.date, '2026-05-20');
      controller.dismissPending();

      // Seen: the date is what marks it, and it is not shown again.
      expect(controller.lastShownDate, '2026-05-20');
      expect(controller.pendingAnnouncement, isNull);

      // A later announcement with the same words is a different announcement.
      final second = AnnouncementController(
        service: _FixedService(const Announcement(html: '<p>same words</p>', date: '2026-05-21')),
      );
      await second.init();
      expect(second.pendingAnnouncement?.date, '2026-05-21');
    });
  });
}
