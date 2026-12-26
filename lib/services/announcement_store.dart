import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/announcement.dart';

/// Persisted protocol state for the announcement feature (ADR-001).
///
/// ADR-001 § *Client-side semantics* names four things a client keeps across
/// launches: the last announcement date, the persistence flag, the cached HTML,
/// and — for the analytics piggyback — the install identity. They live here
/// so the protocol state has exactly one home.
///
/// See also:
///   lib/services/announcement_service.dart - the client that reads this state and writes it back.
///   lib/state/announcement_controller.dart - the lifecycle that drives both.
class AnnouncementStore {
  static const _kInstallId = 'ann_install_id';
  static const _kInstallDate = 'ann_install_date';
  static const _kLaunchCount = 'ann_launch_count';
  static const _kAnalyticsOptIn = 'ann_analytics_opt_in';
  static const _kConsentAsked = 'ann_consent_asked';
  static const _kLastAnnouncementDate = 'ann_last_date';
  static const _kCachedHtml = 'ann_cached_html';
  static const _kCachedPersistent = 'ann_cached_persistent';
  static const _kLastHtml = 'ann_last_html';
  static const _kLastShownDate = 'ann_last_shown_date';

  /// The saved-search lists whose queries are counted as the primary
  /// container count. The count is of *distinct queries*; the text itself
  /// never leaves the device.
  static const listHistoryKeys = ['combined_history', 'ble_history', 'wifi_history'];

  /// The other saved-search list: the app's recent-searches service, stored
  /// as a JSON array of `{query, timestamp}`.
  static const _kRecentSearchKey = 'sh_entries';

  final SharedPreferences _prefs;

  AnnouncementStore(this._prefs);

  /// The install's identity: a random UUIDv4 minted on first launch and kept
  /// for the life of the install.
  ///
  /// WHY a random UUID and not something derived from the device: ADR-001
  /// requires the install id to identify an install, not a person or a handset.
  /// Uninstalling clears the app's storage, so a reinstall mints a new id — the
  /// two installs are not linkable.
  String get installId {
    final existing = _prefs.getString(_kInstallId);
    if (existing != null && existing.isNotEmpty) return existing;
    final minted = generateInstallId();
    _prefs.setString(_kInstallId, minted);
    return minted;
  }

  /// The date of the first launch, as `YYYY-MM-DD`.
  String get installDate => _prefs.getString(_kInstallDate) ?? '';

  /// Total launches since install.
  int get launchCount => _prefs.getInt(_kLaunchCount) ?? 0;

  /// Whether the user consented to the extended analytics fields.
  ///
  /// WHY the default is refusal: the extended fields — OS version, locale,
  /// launch count, days since install and the two counters — are opt-in, and
  /// the answer that is in force until the user answers is this one. It was
  /// the other way round: the prompt opened with the box ticked, and the same
  /// flag was the value in force until the user touched it, so dismissing the
  /// panel untouched recorded consent the user had never given. The sibling
  /// product found the same thing and settled it the same way.
  ///
  /// A refusal still sends ADR-001's six required fields — the install id,
  /// the platform, the build and the opt-in flag itself — because those are
  /// what makes the request an announcement check rather than an anonymous
  /// one. What a refusal stops is the tier that describes the user.
  bool get analyticsOptIn => _prefs.getBool(_kAnalyticsOptIn) ?? false;

  /// Whether the consent prompt has already been shown on this install.
  bool get consentAsked => _prefs.getBool(_kConsentAsked) ?? false;

  /// The date of the last announcement the user was shown, `YYYY-MM-DD`.
  ///
  /// This is the server's own `X-Announcement-Date`, stored verbatim. It is
  /// never the wall clock: a wall-clock timestamp sorts after the same-day
  /// announcement it would have to outrank, and that announcement would then
  /// never surface.
  String? get lastAnnouncementDate => _prefs.getString(_kLastAnnouncementDate);

  /// The cached announcement fragment, if one is cached.
  ///
  /// This is ADR-001's cache slot: a one-off announcement is wiped when the
  /// user dismisses it.
  String? get cachedHtml => _prefs.getString(_kCachedHtml);

  /// Whether the cached announcement survives dismissal.
  bool get cachedPersistent => _prefs.getBool(_kCachedPersistent) ?? false;

  /// The newest announcement the app has ever received, kept for the Help
  /// dialog.
  ///
  /// WHY it is separate from [cachedHtml]: ADR-001 wipes the cache of a
  /// one-off announcement on dismissal, and the Help entry has to stay
  /// reachable afterwards — an announcement the user has read is still an
  /// announcement they can go and read again.
  String? get lastHtml => _prefs.getString(_kLastHtml);

  /// The date of the announcement the user has already been shown, verbatim
  /// from the server's `X-Announcement-Date`.
  ///
  /// WHY the date and not the content: the date is what makes an
  /// announcement distinct. Keying on the body would hide a new announcement
  /// whose text repeats an old one.
  String? get lastShownDate => _prefs.getString(_kLastShownDate);

  /// How many distinct search queries this install has saved — the primary
  /// container count of ADR-001's generic counters.
  ///
  /// WHY a count: the queries themselves are the most private thing the app
  /// holds. Only how many there are is ever reported.
  int get savedQueryCount {
    final queries = <String>{};
    for (final key in listHistoryKeys) {
      for (final query in _prefs.getStringList(key) ?? const <String>[]) {
        if (query.isNotEmpty && query != '*') queries.add(query);
      }
    }
    final raw = _prefs.getString(_kRecentSearchKey);
    if (raw != null) {
      try {
        final entries = jsonDecode(raw);
        if (entries is List) {
          for (final entry in entries) {
            if (entry is Map && entry['query'] is String) {
              final query = (entry['query'] as String).trim();
              if (query.isNotEmpty) queries.add(query);
            }
          }
        }
      } catch (_) {
        // WHY silent: a corrupt history is the app's problem, not the
        // announcement protocol's. It costs one counter, not the fetch.
      }
    }
    return queries.length;
  }

  /// Records a cold start: stamps the install date on the first launch and
  /// counts every launch after it.
  void recordLaunch(DateTime now) {
    if (installDate.isEmpty) {
      _prefs.setString(_kInstallDate, _dateOf(now));
    }
    _prefs.setInt(_kLaunchCount, launchCount + 1);
  }

  /// Whole days since the first launch.
  int daysSinceInstall(DateTime now) {
    final installed = installDate;
    if (installed.isEmpty) return 0;
    final then = DateTime.tryParse(installed);
    if (then == null) return 0;
    final days = now.difference(then).inDays;
    return days < 0 ? 0 : days;
  }

  void setAnalyticsOptIn(bool value) => _prefs.setBool(_kAnalyticsOptIn, value);

  void markConsentAsked() => _prefs.setBool(_kConsentAsked, true);

  /// Stores a freshly fetched announcement: it replaces the cache whatever the
  /// previous entry was (ADR-001 § *Replacement*), and the date advances.
  void storeAnnouncement(Announcement announcement) {
    _prefs.setString(_kCachedHtml, announcement.html);
    _prefs.setBool(_kCachedPersistent, announcement.persistent);
    _prefs.setString(_kLastHtml, announcement.html);
    _prefs.setString(_kLastAnnouncementDate, announcement.date);
  }

  /// Moves the protocol cursor without touching the cache.
  ///
  /// Used when the server resends an announcement the user has already read:
  /// the date advances so the server stops sending it, but a one-off
  /// announcement that was wiped on dismissal is not resurrected.
  void advanceDate(String date) => _prefs.setString(_kLastAnnouncementDate, date);

  /// Records that the user has seen the announcement dated [date].
  void markShown(String date) => _prefs.setString(_kLastShownDate, date);

  /// Applies ADR-001's dismissal rule: a one-off announcement is wiped from
  /// the protocol's cache, a persistent one is kept. The stored date is kept
  /// either way — it is what makes the server not resend it, and it is what
  /// stops the startup dialog showing the same announcement twice.
  void dismiss() {
    if (!cachedPersistent) {
      _prefs.remove(_kCachedHtml);
      _prefs.remove(_kCachedPersistent);
    }
  }

  /// A UUIDv4 from the platform's secure RNG.
  static String generateInstallId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  static String _dateOf(DateTime now) =>
      '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}
