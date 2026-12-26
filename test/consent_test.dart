import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sigdetect/state/announcement_controller.dart';
import 'package:sigdetect/services/announcement_store.dart';

/// The consent rules, pinned.
///
/// WHY these are tests and not a comment: the bug they guard against is not a
/// crash but a silent default. A prompt that opens with the box ticked, and
/// whose dismissal is not recorded, does two wrong things at once: it sends
/// the extended tier of the analytics token without anyone having agreed to
/// it, and it asks again on every launch until the user finally taps a
/// button. Neither shows up as an error — the request still succeeds, the
/// tests still pass, and the only symptom is that the app reports more about
/// its user than it was told to.
void main() {
  group('the analytics consent', () {
    test('is refused until the user agrees', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AnnouncementStore(await SharedPreferences.getInstance());

      // The default is the refusal, not consent: the value in force until
      // the user answers is the one that must not describe them.
      expect(store.analyticsOptIn, isFalse);
      expect(store.consentAsked, isFalse);
    });

    test('is recorded when the prompt is dismissed untouched', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AnnouncementStore(await SharedPreferences.getInstance());
      final controller = AnnouncementController();
      await controller.init();

      expect(controller.needsConsent, isTrue);

      // A dismissal keeps the answer that was in force, which is the refusal.
      controller.markConsentAsked();

      expect(store.consentAsked, isTrue);
      expect(store.analyticsOptIn, isFalse);
      // And it is not asked again: a prompt that returns every launch is a
      // nag, and the sibling settled this the same way.
      expect(controller.needsConsent, isFalse);
    });

    test('keeps the answer the user actually gave', () async {
      SharedPreferences.setMockInitialValues({});
      final store = AnnouncementStore(await SharedPreferences.getInstance());
      final controller = AnnouncementController();
      await controller.init();

      controller.setAnalyticsOptIn(true);

      expect(store.analyticsOptIn, isTrue);
      expect(store.consentAsked, isTrue);
    });

    test('survives a restart, so the answer is asked once', () async {
      SharedPreferences.setMockInitialValues({});
      final first = AnnouncementStore(await SharedPreferences.getInstance());
      first.setAnalyticsOptIn(true);
      first.markConsentAsked();

      final reopened = AnnouncementStore(await SharedPreferences.getInstance());
      expect(reopened.analyticsOptIn, isTrue);
      expect(reopened.consentAsked, isTrue);
    });
  });
}
