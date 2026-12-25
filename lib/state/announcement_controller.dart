import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../main.dart' show appBuild, appVersion;
import '../models/announcement.dart';
import '../services/announcement_service.dart';
import '../services/announcement_store.dart';

/// Drives the announcement lifecycle: fetch on cold start, decide what to
/// show, apply ADR-001's dismissal rule, and own the analytics consent.
///
/// See also:
///   lib/services/announcement_service.dart - the protocol client.
///   lib/services/announcement_store.dart - the persisted protocol state.
///   lib/state/app_state.dart - the app-facing surface of this controller.
///   lib/ui/announcement_dialog.dart - the surfaces this controller feeds.
class AnnouncementController extends ChangeNotifier {
  final AnnouncementService? _injectedService;

  /// How many devices this install has matched, reported as the primary item
  /// count.
  ///
  /// WHY a callback and not a value: the count belongs to the app's scan
  /// state, and the fetch happens later than the scan that produces it.
  final int Function()? _matchedDeviceCount;

  AnnouncementService? _service;
  AnnouncementStore? _store;
  bool _ready = false;
  bool _fetching = false;

  AnnouncementController({
    AnnouncementService? service,
    int Function()? matchedDeviceCount,
  })  : _injectedService = service,
        _matchedDeviceCount = matchedDeviceCount;

  /// Whether the controller has loaded its persisted state.
  bool get isReady => _ready;

  /// Whether a fetch is in flight.
  bool get isFetching => _fetching;

  /// The announcement waiting to be shown, if any.
  ///
  /// WHY it is the date and not the content that decides: the server dates
  /// every announcement, and a new date is a new announcement even when the
  /// text is identical to an earlier one.
  Announcement? get pendingAnnouncement {
    final store = _store;
    if (store == null) return null;
    final html = store.cachedHtml;
    final date = store.lastAnnouncementDate;
    if (html == null || html.isEmpty || date == null || date.isEmpty) return null;
    if (store.lastShownDate == date) return null;
    return Announcement(html: html, date: date, persistent: store.cachedPersistent);
  }

  /// The newest announcement the app has received, whether or not it has been
  /// shown. The Help dialog shows this one.
  Announcement? get lastAnnouncement {
    final store = _store;
    final html = store?.lastHtml;
    if (store == null || html == null || html.isEmpty) return null;
    return Announcement(
      html: html,
      date: store.lastAnnouncementDate ?? '',
      persistent: store.cachedPersistent,
    );
  }

  /// The date of the announcement the user has already been shown, verbatim
  /// from the server's `X-Announcement-Date`.
  String? get lastShownDate => _store?.lastShownDate;

  /// Whether the user has been asked for analytics consent on this install.
  bool get needsConsent => _store != null && !_store!.consentAsked;

  /// Whether the user consented to the extended analytics fields.
  bool get analyticsOptIn => _store?.analyticsOptIn ?? true;

  /// Loads the persisted state, counts this launch and fetches.
  Future<void> init() async {
    if (_ready) return;
    final prefs = await SharedPreferences.getInstance();
    _store = AnnouncementStore(prefs);
    _service = _injectedService ?? AnnouncementService();
    _store!.recordLaunch(DateTime.now());
    _ready = true;
    notifyListeners();
    await refresh();
  }

  /// Fetches the newest announcement and decides whether it is worth showing.
  ///
  /// Every failure is a no-op: no announcement, no state change, no error.
  Future<void> refresh() async {
    final store = _store;
    final service = _service;
    if (store == null || service == null || _fetching) return;
    _fetching = true;
    notifyListeners();
    try {
      final token = AnnouncementService.encodeInstallToken(await _buildAnalytics());
      final announcement = await service.fetch(
        newerThan: store.lastAnnouncementDate,
        installToken: token,
      );
      if (announcement != null) {
        // A newer announcement REPLACES the cache, whatever was in it
        // (ADR-001 § *Replacement*). Whether it is *shown* is decided by the
        // date, not by the cache being empty.
        store.storeAnnouncement(announcement);
      }
    } finally {
      _fetching = false;
      notifyListeners();
    }
  }

  /// Records that the user has seen the pending announcement and applies
  /// ADR-001's dismissal rule to the cache.
  void dismissPending() {
    final pending = pendingAnnouncement;
    if (pending == null) return;
    _store?.markShown(pending.date);
    _store?.dismiss();
    notifyListeners();
  }

  /// Sets the consent flag and remembers that the prompt was answered.
  void setAnalyticsOptIn(bool value) {
    _store?.setAnalyticsOptIn(value);
    _store?.markConsentAsked();
    notifyListeners();
  }

  /// Remembers that the consent prompt was shown, keeping the current answer.
  void markConsentAsked() {
    _store?.markConsentAsked();
    notifyListeners();
  }

  /// Builds the analytics event for this launch.
  ///
  /// WHY the counters are counts and never content: ADR-001's two generic
  /// counters are app-defined, and the only thing sigdetect may report is how
  /// much the app holds — never the text the user searched for, the devices it
  /// found, or anything about the handset.
  Future<InstallAnalytics> _buildAnalytics() async {
    final store = _store!;
    final optIn = store.analyticsOptIn;
    return InstallAnalytics(
      installId: store.installId,
      platform: _platformName(),
      appVersion: appVersion,
      build: appBuild,
      optIn: optIn,
      osMajor: optIn ? await _osMajor() : null,
      locale: optIn ? PlatformDispatcher.instance.locale.toLanguageTag() : null,
      launchCount: optIn ? store.launchCount : null,
      daysSinceInstall: optIn ? store.daysSinceInstall(DateTime.now()) : null,
      listCount: optIn ? store.savedQueryCount : null,
      taskCount: optIn ? _matchedDeviceCount?.call() : null,
    );
  }

  Future<int?> _osMajor() async {
    try {
      if (Platform.isAndroid) {
        final info = await DeviceInfoPlugin().androidInfo;
        return info.version.sdkInt;
      }
      if (Platform.isIOS) {
        final info = await DeviceInfoPlugin().iosInfo;
        return int.tryParse(info.systemVersion.split('.').first);
      }
    } catch (_) {
      // WHY silent: an unknown OS version is not worth failing a fetch over.
    }
    return null;
  }

  /// ADR-001's platform vocabulary, extended with the desktop target this
  /// repository also builds.
  static String _platformName() {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isLinux) return 'linux';
    if (Platform.isWindows) return 'windows';
    return 'web';
  }

  @override
  void dispose() {
    _service?.dispose();
    super.dispose();
  }
}
