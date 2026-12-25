import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/announcement.dart';

/// Base URL of the pub that serves the announcement function.
///
/// WHY a define and not a constant in code: ADR-001 requires the client to be
/// route-agnostic, so the *route* lives in this value and the *function path*
/// is appended by the client. Pointing the app at an alias, a custom domain or
/// a staging host is then a build flag, not a release.
///
///     flutter run --dart-define=ANNOUNCEMENT_BASE_URL=http://localhost:8080
const String kAnnouncementBaseUrl = String.fromEnvironment(
  'ANNOUNCEMENT_BASE_URL',
  defaultValue: 'https://snowcreeksoftware.com/sigdetect',
);

/// The function path ADR-001 fixes. The route that carries it is the host's
/// business; the client only ever appends this.
const String kAnnouncementFunctionPath = '/fn/latest_announcement';

/// The header the analytics piggyback rides in.
///
/// WHY a header and not a query parameter: the CDN's cache key is the URL, so
/// a per-install value in the query string makes every request a unique cache
/// entry and defeats the edge caching the whole protocol depends on. ADR-001
/// calls the query-parameter form (`t`) deprecated; this client never emits
/// it.
const String kInstallTokenHeader = 'X-Install-Token';

/// A request as it goes on the wire.
///
/// Exposed as a value so the wire shape — the query string and the headers —
/// can be inspected and asserted without standing up a server.
class AnnouncementRequest {
  final Uri uri;
  final Map<String, String> headers;

  const AnnouncementRequest({required this.uri, this.headers = const {}});
}

/// Client for the freeloadr announcement protocol (ADR-001).
///
/// See also:
///   lib/models/announcement.dart - the announcement and the analytics event.
///   lib/services/announcement_store.dart - the persisted protocol state.
///   lib/state/announcement_controller.dart - the fetch/display lifecycle.
class AnnouncementService {
  /// The host-supplied base URL. Only the function path is appended to it.
  final Uri baseUri;

  final HttpClient _httpClient;
  final bool _ownsClient;
  final Duration _timeout;

  AnnouncementService({
    Uri? baseUri,
    HttpClient? httpClient,
    Duration timeout = const Duration(seconds: 5),
  })  : baseUri = baseUri ?? Uri.parse(kAnnouncementBaseUrl),
        _httpClient = httpClient ?? HttpClient(),
        _ownsClient = httpClient == null,
        _timeout = timeout;

  /// The endpoint, route-agnostic: base URL + `/fn/latest_announcement`.
  ///
  /// [newerThan] is the date of the last announcement the user saw, and it is
  /// sent as a DATE. ADR-001 § *Why date-only `newer_than`?*: a stored
  /// `2026-05-19T02:55:26Z` sorts after the announcement `2026-05-19`, so a
  /// same-day announcement published later would never surface. [normalizeDate]
  /// truncates anything longer than a date, and the store only ever writes
  /// back the server's own `X-Announcement-Date` value.
  Uri endpoint({String? newerThan}) {
    final basePath = baseUri.path.replaceFirst(RegExp(r'/+$'), '');
    final date = normalizeDate(newerThan);
    return baseUri.replace(
      path: '$basePath$kAnnouncementFunctionPath',
      queryParameters: date == null ? null : {'newer_than': date},
    );
  }

  /// Builds the request without sending it.
  ///
  /// WHY this is separate from [fetch]: the two things ADR-001 is strict
  /// about — a date-only `newer_than`, and the analytics token in a header
  /// rather than the query string — are exactly the things a live server
  /// makes hard to observe. As a value they can be inspected directly.
  AnnouncementRequest buildRequest({String? newerThan, String? installToken}) {
    final headers = <String, String>{'Accept': 'text/html'};
    if (installToken != null && installToken.isNotEmpty) {
      headers[kInstallTokenHeader] = installToken;
    }
    return AnnouncementRequest(uri: endpoint(newerThan: newerThan), headers: headers);
  }

  /// Fetches the newest announcement newer than [newerThan].
  ///
  /// Returns null for every "nothing to show" outcome: 204 (nothing newer),
  /// any error status, a malformed response, and any network failure. ADR-001
  /// requires all of those to be no-ops — no state change, no cache clear, no
  /// exception reaching the caller.
  Future<Announcement?> fetch({String? newerThan, String? installToken}) async {
    final request = buildRequest(newerThan: newerThan, installToken: installToken);
    try {
      final clientRequest = await _httpClient.getUrl(request.uri).timeout(_timeout);
      request.headers.forEach(clientRequest.headers.set);
      final response = await clientRequest.close().timeout(_timeout);
      final body = await response.transform(utf8.decoder).join();

      if (response.statusCode != HttpStatus.ok) return null;

      // ADR-001: the client MUST store X-Announcement-Date verbatim. Without
      // it there is no date to send back as `newer_than`, and a response
      // missing it is malformed — so it is treated as a no-op.
      final date = normalizeDate(response.headers.value('x-announcement-date'));
      if (date == null) return null;

      return Announcement(
        html: body,
        date: date,
        persistent: response.headers.value('x-announcement-persistent')?.toLowerCase() == 'true',
      );
    } catch (_) {
      // WHY silent: an announcement is never worth an error dialog, a retry
      // storm, or a crash on a phone that is out of coverage.
      return null;
    }
  }

  /// Normalises a date to ADR-001's `YYYY-MM-DD` form, or null if it is not a
  /// date at all.
  ///
  /// Anything longer than ten characters is truncated to its date part, which
  /// is what makes a legacy timestamp harmless instead of fatal.
  static String? normalizeDate(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.length < 10) return null;
    final head = trimmed.substring(0, 10);
    if (!_datePattern.hasMatch(head)) return null;
    return head;
  }

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Encodes the analytics event as ADR-001's `X-Install-Token` value: the
  /// base64url encoding of the canonical v1 JSON object, unpadded.
  static String encodeInstallToken(InstallAnalytics analytics) {
    final encoded = base64Url.encode(utf8.encode(jsonEncode(analytics.toJson())));
    return encoded.replaceAll('=', '');
  }

  void dispose() {
    if (_ownsClient) _httpClient.close(force: true);
  }
}
