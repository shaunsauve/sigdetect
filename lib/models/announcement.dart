/// Payloads of the freeloadr announcement protocol (ADR-001).
///
/// See also:
///   lib/services/announcement_service.dart - the HTTP client that produces and consumes these.
///   lib/services/announcement_store.dart - where both are persisted between launches.
library;

/// One announcement as delivered by the endpoint.
///
/// [html] is an HTML *fragment*, not a document: the app injects it into its own
/// themed shell and styles the element set ADR-001 guarantees (h1, h2, p, ul,
/// li, b, a, .divider). See `lib/ui/announcement_fragment.dart` for that shell.
class Announcement {
  /// The fragment, verbatim as the server returned it.
  final String html;

  /// The announcement's identifying date (`X-Announcement-Date`), stored and
  /// sent back verbatim. ADR-001 requires a DATE here, never a timestamp: a
  /// stored `2026-05-19T02:55:26Z` sorts after the same-day announcement
  /// `2026-05-19`, so that announcement would never surface again.
  final String date;

  /// Whether the announcement survives the user dismissing it
  /// (`X-Announcement-Persistent`). A one-off announcement is wiped on
  /// dismissal; a persistent one stays cached for the Help panel.
  final bool persistent;

  const Announcement({
    required this.html,
    required this.date,
    this.persistent = false,
  });

  /// The announcement's identity, for the "show it once" rule.
  ///
  /// WHY the date and not the content: the server dates every announcement
  /// with `X-Announcement-Date`, and that date is what makes an announcement
  /// *distinct*. Keying on the body would hide a new announcement whose text
  /// happens to repeat an old one — the user would never see it.
  String get key => date;
}

/// The analytics event carried in the `X-Install-Token` header — ADR-001's
/// canonical v1 schema, field for field.
///
/// The names are ADR-001's, not this app's: the server drops any event whose
/// `v` it does not accept, and a renamed field is dropped by the ingestion
/// allowlist before it reaches any sink.
class InstallAnalytics {
  /// Schema version. Currently 1 — this is *not* the app version.
  static const int schemaVersion = 1;

  /// A random UUIDv4 minted on first launch and persisted for the life of
  /// the install. Opaque to the server: not derived from a device, account or
  /// advertising identifier, and a reinstall mints a new one.
  final String installId;

  /// `android`, `ios` or `web` — the platform vocabulary ADR-001 defines.
  final String platform;

  /// The app's version name, e.g. `1.0.0`.
  final String appVersion;

  /// The app's build number, e.g. `120`.
  final int build;

  /// Whether the user consented to the extended fields below. When false,
  /// every one of them is omitted — the event is the minimum needed to count
  /// installs by platform and version.
  final bool optIn;

  /// OS major version (Android API level, iOS major).
  final int? osMajor;

  /// BCP 47 locale tag, e.g. `en-US`.
  final String? locale;

  /// Total launches since install.
  final int? launchCount;

  /// Whole days since the first launch.
  final int? daysSinceInstall;

  /// Generic counter: primary *container* count — for sigdetect, how many
  /// distinct search queries the user has saved.
  ///
  /// WHY a count and not the queries themselves: ADR-001's framing is
  /// "notebooks/notes", "albums/photos" — a count of what the install holds.
  /// The text the user searched for is the app's most private data (E9
  /// assumption 4) and never leaves the device.
  final int? listCount;

  /// Generic counter: primary *item* count — for sigdetect, how many devices
  /// the app has matched.
  ///
  /// WHY a count and not the devices: a device identifier says where the
  /// user is and which hardware is nearby. Only the number of matches is
  /// reported.
  final int? taskCount;

  const InstallAnalytics({
    required this.installId,
    required this.platform,
    required this.appVersion,
    required this.build,
    required this.optIn,
    this.osMajor,
    this.locale,
    this.launchCount,
    this.daysSinceInstall,
    this.listCount,
    this.taskCount,
  });

  /// The event as ADR-001 v1 defines it.
  ///
  /// The opt-in gate is structural, not a convention: the extended fields are
  /// only ever added to the map when [optIn] is true, so there is no way to
  /// leak one by forgetting a check at a call site.
  Map<String, dynamic> toJson() {
    final event = <String, dynamic>{
      'v': schemaVersion,
      'install_id': installId,
      'platform': platform,
      'app_version': appVersion,
      'build': build,
      'opt_in': optIn,
    };
    if (!optIn) return event;
    if (osMajor != null) event['os_major'] = osMajor;
    if (locale != null) event['locale'] = locale;
    if (launchCount != null) event['launch_count'] = launchCount;
    if (daysSinceInstall != null) event['days_since_install'] = daysSinceInstall;
    if (listCount != null) event['list_count'] = listCount;
    if (taskCount != null) event['task_count'] = taskCount;
    return event;
  }
}
