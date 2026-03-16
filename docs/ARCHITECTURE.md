# Architecture

## Overview

sigdetect is a Flutter mobile app with a reactive pipeline: **Scan → Match → Display + Audio**, plus lightweight utility flows (local search history, remote announcements, and static content pages). Core scanning works offline; content retrieval is best-effort with local cache fallback. Backend content (About, Help pages, announcements) is hosted on freeloadr and served via Cloudflare edge.

```
┌─────────────┐     ┌──────────────┐     ┌─────────────┐
│ BleScanner   │────▶│              │     │             │
│ (flutter_    │     │  MatchEngine │────▶│   AppState   │
│  blue_plus)  │     │  (substring  │     │  (matched    │
├─────────────┤     │   filter)    │     │   devices,   │
│ WifiScanner  │────▶│              │     │   status)    │
│ (wifi_scan)  │     └──────────────┘     └──────┬──────┘
│ Android only │                                  │
└─────────────┘                            ┌─────▼──────┐
                                           │    UI      │
                                           │ (single    │
                                           │  screen)   │
                                           ├────────────┤
                                           │AudioEngine │
                                           │ (tones,    │
                                           │  pulsing)  │
                                           └────────────┘

                    ┌──────────────────────────────────────┐
                    │         freeloadr (NAS)               │
                    │                                      │
  App ──HTTPS──▶    │  Cloudflare Edge ──▶ Engine           │
                    │  /sites/{site}/p/{slug}/  → Pages    │
                    │  /sites/{site}/fn/{name}  → Functions│
                    │  /sites/{site}/pb/*       → PocketBase│
                    └──────────────────────────────────────┘
```

## Components

### ScanService (abstract)
- **Purpose:** Unified interface over BLE and WiFi scanning
- **Responsibilities:** Start/stop scans, emit stream of `ScannedDevice` results
- **Interface:** `Stream<List<ScannedDevice>> startScan()`, `void stopScan()`
- **Implementations:**
  - `BleScanner` — wraps `flutter_blue_plus`. Continuous scan, emits on each advertisement. Cross-platform.
  - `WifiScanner` — wraps `wifi_scan`. Periodic scan (respects Android throttle). Android only. Returns empty on iOS.
- **Constraints:** Must request permissions before scanning (location on Android, Bluetooth on both)

### MatchEngine
- **Purpose:** Filters scan results against user's substring query
- **Responsibilities:** Case-insensitive substring match on device name; merge BLE + WiFi results into unified list; detect first-appearance (discovery) and disappearance (loss) events
- **Interface:** Takes `String query` + `List<ScannedDevice>` → produces `MatchResult` containing matched devices, new discoveries, and losses
- **Dependencies:** None (pure logic)
- **Constraints:** Devices with no advertised name are excluded from matching (but could show as "[unnamed]" in a future raw mode)

### AudioEngine
- **Purpose:** Proximity audio feedback — discovery tone, loss tone, proximity pulsing
- **Responsibilities:**
  - Play discovery tone (short ascending pitch) on first match
  - Play loss tone (short descending pitch — inverse) when device disappears
  - When enabled: repeating beep at interval mapped from RSSI
- **Interface:** `playDiscovery()`, `playLoss()`, `playSinglePulse()`, `updatePulse(int rssi)`, `stopPulse()`, `bool enabled`, `bool hapticsEnabled`
- **Dependencies:** Audio plugin (see Design Decisions)
- **Constraints:** Must not block UI thread; tones must be short and non-annoying

### AppState
- **Purpose:** Central state model driving UI and audio
- **Responsibilities:** Holds query, scan/mode state, matched devices, speaker toggle, selected tracked device, search history, and announcement state
- **Interface:** `ChangeNotifier` — UI rebuilds on change; AudioEngine subscribes to match events
- **Dependencies:** MatchEngine, AudioEngine, SharedPreferences, SearchHistory, AnnouncementService
- **Constraints:** Single instance; persists lightweight session metadata locally

### SearchHistory
- **Purpose:** Persist and expose recent queries for quick reuse
- **Responsibilities:** Deduplicate, cap, store, and load recent search entries from SharedPreferences
- **Interface:** `entries`, `add(String query)`
- **Dependencies:** `shared_preferences`

### AnnouncementService
- **Purpose:** Fetch optional informational HTML for startup/about surfaces
- **Responsibilities:** Build request payload, POST to freeloadr function endpoint, parse response, and cache fallback content
- **Interface:** `checkForAnnouncement(...)`, `generateInstallId()`
- **Dependencies:** `http`, `device_info_plus`, `geolocator`, `network_info_plus`
- **Constraints:** Fail silently; never block scanning flow
- **Backend:** freeloadr function at `{siteUrl}/fn/announcement` (see Freeloadr Integration)

### ContentService
- **Purpose:** Fetch and cache static page content (About, Help) from freeloadr
- **Responsibilities:** Fetch HTML from freeloadr page URLs, cache in SharedPreferences, serve cached content when offline
- **Interface:** `fetchPage(String slug)` → cached HTML string
- **Dependencies:** `http`, `shared_preferences`
- **Constraints:** Fail silently; always fall back to cached content or compile-time brand defaults

### UI (Single Screen)
- **Purpose:** Minimal interface — enter substring, see results, toggle speaker, go back
- **Responsibilities:**
  - **Input state:** Text field + scan type selector (BLE / WiFi / Both) + "Scan" button
  - **Scanning state:** Shows matched device(s) with name + RSSI + signal bar, speaker toggle, "Stop/New Search" button
- **Dependencies:** AppState (via ChangeNotifier / Provider)
- **Constraints:** One screen, two visual states. No navigation stack needed — just swap between input and scanning views within a single page.

### PermissionHandler
- **Purpose:** Request and check runtime permissions before scanning
- **Responsibilities:** Request Bluetooth, location (Android), and nearby devices permissions. Show rationale if denied.
- **Interface:** `Future<bool> ensurePermissions(ScanType type)`
- **Dependencies:** `permission_handler` package
- **Constraints:** Must handle "permanently denied" gracefully (direct to settings)

## Data Model

```dart
enum ScanType { ble, wifi, both }

enum DeviceSource { ble, wifi }

class ScannedDevice {
  final String name;       // Advertised name (may be empty)
  final String id;         // MAC or platform ID
  final int rssi;          // Signal strength in dBm
  final DeviceSource source;
}

class MatchResult {
  final List<ScannedDevice> matched;    // Currently visible matches
  final List<ScannedDevice> discovered; // New since last cycle
  final List<ScannedDevice> lost;       // Gone since last cycle
}
```

## Data Flow

### Scanning (core, offline)
1. User types substring, selects scan type, taps "Scan"
2. `PermissionHandler.ensurePermissions()` → request if needed
3. `BleScanner` and/or `WifiScanner` start emitting `List<ScannedDevice>` streams
4. Streams merge → `MatchEngine.filter(query, devices)` → `MatchResult`
5. `AppState` updates: matched devices, discovery/loss events
6. UI rebuilds: shows device list with RSSI
7. `AudioEngine` reacts: discovery tone on new match, loss tone on disappearance, proximity pulse if enabled

### Content (network, best-effort)
8. Startup: `AnnouncementService` POSTs device telemetry to `{siteUrl}/fn/announcement` → receives HTML + display policy → caches locally
9. Help dialog: `ContentService` fetches About/Help pages from `{siteUrl}/p/{slug}/` → renders via `flutter_html` → falls back to cached HTML or compile-time brand defaults

## RSSI → Pulse Interval Mapping

```
RSSI range:     -100 dBm (far) ──────── -30 dBm (close)
Pulse interval:  2500ms (slow)  ──────── 200ms (fast)

Formula:
  pct = clamp((rssi + 100) / 70, 0..1)
  interval = 2500 - (pct^2 * 2300)
```

## Design Decisions

| Decision | Rationale | Alternatives Considered |
|----------|-----------|------------------------|
| Flutter (Dart) | Cross-platform; Android-first, iOS later with same codebase | Native Kotlin (no iOS path), React Native (weaker BLE ecosystem) |
| `flutter_blue_plus` for BLE | Most active Flutter BLE package; scan + RSSI without pairing | `flutter_reactive_ble` (also viable, slightly different API) |
| `wifi_scan` for WiFi | Thin wrapper over Android WifiManager; simple API | Platform channel (more work, same result) |
| Pre-recorded WAV tones via `audioplayers` | Simple, low-latency, no synthesis needed; bundled as assets | `flutter_soloud` (complex), raw PCM platform channel (over-engineered), `ToneGenerator` via platform channel (Android-only) |
| `ChangeNotifier` + `Provider` for state | Sufficient for single-screen app; no need for Riverpod/Bloc complexity | Riverpod (overkill), Bloc (overkill), raw StatefulWidget (too tangled) |
| Single screen with two visual states | Matches "minimal UX" vision; no navigation overhead | Two-screen Navigator (unnecessary complexity for this flow) |
| Timer-based pulse with variable interval | Simple; cancel and recreate timer when RSSI changes | Animation controller (more complex), isolate (unnecessary) |
| freeloadr for backend content | Self-hosted, edge-cached, site-scoped per brand; content lives in project repo under `freeloadr/`; update pages without app rebuild | Firebase (overkill, vendor lock-in), custom server (reinventing what freeloadr provides), hardcoded content (can't update without rebuild) |
| Static pages for About/Help | Content rarely changes; edge-cached; no server logic needed; rendered in-app via `flutter_html` | WebView (heavier, navigation issues), in-app hardcoding (can't update without rebuild) |
| freeloadr function for announcements | Server-side filtering by device/version/platform; `ctx.pb` gives free DB access for announcement storage | Static page with data.json (can't filter), raw custom endpoint (reinventing what freeloadr provides) |
| One freeloadr site per brand | Natural isolation; pages, functions, PB collections all scoped automatically by site_id | Single site with brand prefixes (no isolation, messy) |

## Technical Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Android WiFi scan throttle (4/2min) | WiFi RSSI updates too slow for smooth proximity pulsing | Use WiFi for coarse detect; rely on BLE for proximity. Document limitation. |
| BLE devices with empty/null names | Can't substring match unnamed devices | Filter out; show count of unnamed devices as info |
| RSSI jitter (fluctuates ±10 dBm) | Pulse rate would jump erratically | Smooth RSSI with exponential moving average (EMA) before mapping to interval |
| Audio latency on some Android devices | Pulse timing feels laggy | Use short pre-rendered WAVs and `audioplayers` media player mode for broader device compatibility |
| Permission denial | App non-functional without BLE/location perms | Clear rationale UI; handle "permanently denied" → open settings |
| NAS offline | About/Help/Announcements unavailable | Local cache fallback (SharedPreferences); compile-time brand defaults always render; core scanning unaffected |
| Cloudflare cache miss on cold start | First fetch ~200ms vs ~20ms cached | Negligible; app pre-fetches on startup; subsequent loads hit edge |

## File Structure (Flutter)

```
lib/
├─ main.dart                    # App entry, Provider setup
├─ models/
│  ├─ scanned_device.dart       # ScannedDevice, DeviceSource, ScanType, AppMode
│  ├─ match_result.dart         # MatchResult
│  ├─ search_entry.dart         # Search history entry
│  └─ announcement.dart         # Announcement payload
├─ services/
│  ├─ ble_scanner.dart          # BLE scanning via flutter_blue_plus
│  ├─ wifi_scanner.dart         # WiFi scanning via wifi_scan
│  ├─ match_engine.dart         # Substring filter + discovery/loss detection
│  ├─ audio_engine.dart         # Tone playback + proximity pulsing + haptics
│  ├─ permission_handler.dart   # Runtime permission requests
│  ├─ search_history.dart       # Local recent-query persistence
│  ├─ announcement_service.dart # Remote announcement fetch via freeloadr function
│  └─ content_service.dart      # Fetch + cache About/Help pages from freeloadr
├─ state/
│  └─ app_state.dart            # ChangeNotifier central state
└─ ui/
   ├─ scan_screen.dart          # Single screen (input + results states)
   └─ widgets/
      ├─ signal_indicator.dart  # RSSI visual bar
      └─ device_tile.dart       # Matched device row
assets/
├─ tones/
│  ├─ discovery.wav             # Short ascending tone
│  ├─ loss.wav                  # Short descending tone
│  └─ pulse.wav                 # Single short beep for proximity
```

## White-Label / Brand System

### Overview
The app supports per-customer white-label builds. Each brand is defined by two files and maps to a freeloadr site. The in-app visual experience is identical across all brands — only the help dialog content, app icon, app name, and commercial feature gates vary.

### Brand Configuration

**`brand.properties`** (Android-level)
```properties
applicationId=com.acmecorp.signaldetector
appName=ACME Signal Finder
```
Gradle reads this to set `applicationId` and `resValue "string", "app_name"`. Distinct applicationId allows multiple customer APKs to coexist on the same device.

**`lib/config/brand.dart`** (Dart-level)
```dart
const brand = Brand(
  name: 'ACME Signal Finder',
  tagline: 'Precision wireless detection',
  siteUrl: 'https://yourdomain.com/sites/acme',
  aboutSlug: 'abc123-...',     // → {siteUrl}/p/abc123-.../
  helpSlug: 'def456-...',      // → {siteUrl}/p/def456-.../
  legalNotice: '© 2026 ACME Corp',
  commercial: true,
);
```

**Content URLs derive from `siteUrl`:**
- About page: `{siteUrl}/p/{aboutSlug}/`
- Help page: `{siteUrl}/p/{helpSlug}/`
- Announcements: `{siteUrl}/fn/announcement` (convention)

### Feature Gating
`brand.commercial` gates:
- Hidden debug panel (BLE test screen) — long-press on version number
- Load/Save configuration to file
- Hide config panel toggle

### Help Dialog Architecture
Three-layer content model:
- **Fallback layer** (compile-time, from `brand.dart`): Brand name, tagline, legal notice. Always rendered — ensures help dialog is never empty even without network.
- **Content layer** (freeloadr pages): About and Help HTML fetched from freeloadr static pages via `ContentService`. Cached locally in SharedPreferences. Updated without app rebuild.
- **Announcement layer** (freeloadr function): News, updates fetched via `AnnouncementService` calling `{siteUrl}/fn/announcement`. Dismissable dialog for new content. Cached locally. Fails silently.

### Default Brand
The repo ships with a default `brand.dart` (`commercial: false`, name: "sigdetect") pointing to the `default` freeloadr site. No build args or flags needed for the free build.

## Freeloadr Integration

### Overview
Backend content (About page, Help page, announcements) is hosted on [freeloadr](../../../Users/user/src/freeloadr), a self-hosted content platform running on a Synology NAS behind Cloudflare edge. Each brand maps to a freeloadr site, providing automatic isolation of pages, functions, and data.

### Site Mapping
Each white-label brand = one freeloadr site. The site_id matches the directory name under `freeloadr/` in this repo:

| Brand | Site ID | Content at |
|-------|---------|------------|
| sigdetect (free) | `default` | `freeloadr/default/` |
| ACME (commercial) | `acme` | `freeloadr/acme/` |

### Project Layout

```
sigdetect/
├── lib/                              # Flutter app code
├── freeloadr/                        # ← TRACKED: content authored here
│   ├── default/                      # free edition (site_id: default)
│   │   ├── functions/
│   │   │   └── announcement.js       # announcement endpoint logic
│   │   ├── pages/
│   │   │   ├── about/
│   │   │   │   └── index.html        # About page content
│   │   │   └── help/
│   │   │       └── index.html        # Help page content
│   │   └── pb/
│   │       └── collections.json      # PB schema (announcements collection)
│   └── acme/                         # commercial brand
│       ├── functions/
│       ├── pages/
│       └── pb/
├── .freeloadr/                       # ← GITIGNORED: secrets + state
│   ├── config.json                   # NAS host, API key
│   └── state/
│       ├── default.json              # page IDs/slugs for default site
│       └── acme.json                 # page IDs/slugs for acme site
```

Content (pages, functions, schemas) is source-controlled in `freeloadr/`, editable in the same IDE, reviewed in the same PRs as Flutter code. Only secrets and deployment state live in `.freeloadr/` (gitignored).

### Deploy Workflow

```bash
# One-time setup (per project):
freeloadr init                        # creates freeloadr/default/ + .freeloadr/config.json
freeloadr init acme                   # adds freeloadr/acme/

# Edit content, commit, then push to NAS:
freeloadr push                        # deploys freeloadr/default/
freeloadr push acme                   # deploys freeloadr/acme/
freeloadr push --all                  # deploys all sites
```

### Content Serving

**Static pages (About, Help):**
- Published as freeloadr static pages (`template: "static"`, uploaded `index.html`)
- App fetches `GET {siteUrl}/p/{slug}/` → HTML rendered via `flutter_html`
- Edge-cached at Cloudflare (1hr browser TTL, auto-purged on update via `freeloadr push`)
- `ContentService` caches HTML locally in SharedPreferences for offline fallback

**Announcements:**
- Published as a freeloadr function (`announcement.js`)
- App POSTs device telemetry to `{siteUrl}/fn/announcement`
- Function queries PB `{site}_announcements` collection, filters by version/platform
- Returns `{html, show_dialog}` — same payload format as today
- `AnnouncementService` caches response locally, same fail-silent behavior

### Offline Resilience

All content fetches are best-effort with three fallback layers:
1. **Edge cache hit** — Cloudflare serves cached HTML (~20ms)
2. **Local cache** — SharedPreferences stores last-fetched HTML
3. **Compile-time defaults** — `brand.dart` name, tagline, legal notice always render

Core scanning is fully offline. Content retrieval never blocks the scanning flow.

## Future Considerations
- If WiFi throttle proves too limiting, consider WiFi as "detect only" (no proximity pulse) with BLE as the proximity channel
- iOS build: WifiScanner returns empty; optional future UX refinement is to hide/disable WiFi-only option on iOS
- Background scanning would require foreground service (Android) or background modes (iOS) — significant complexity, defer
- PocketBase collections for per-brand user data (feedback, usage analytics) if needed
- freeloadr function for announcement targeting rules (version ranges, platform filters, geo-fencing)
