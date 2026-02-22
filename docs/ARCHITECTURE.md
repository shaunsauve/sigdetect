# Architecture

## Overview

sigdetect is a Flutter mobile app with a reactive pipeline: **Scan → Match → Display + Audio**, plus lightweight utility flows (local search history and optional remote announcements). Core scanning works offline; announcement retrieval is best-effort with local cache fallback.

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
- **Responsibilities:** Build request payload, POST to endpoint, parse response, and cache fallback content
- **Interface:** `checkForAnnouncement(...)`, `generateInstallId()`
- **Dependencies:** `http`, `device_info_plus`, `geolocator`, `network_info_plus`
- **Constraints:** Fail silently; never block scanning flow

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

1. User types substring, selects scan type, taps "Scan"
2. `PermissionHandler.ensurePermissions()` → request if needed
3. `BleScanner` and/or `WifiScanner` start emitting `List<ScannedDevice>` streams
4. Streams merge → `MatchEngine.filter(query, devices)` → `MatchResult`
5. `AppState` updates: matched devices, discovery/loss events
6. UI rebuilds: shows device list with RSSI
7. `AudioEngine` reacts: discovery tone on new match, loss tone on disappearance, proximity pulse if enabled
8. Startup path asynchronously runs `AnnouncementService`; UI renders remote/cached content when available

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

## Technical Risks

| Risk | Impact | Mitigation |
|------|--------|------------|
| Android WiFi scan throttle (4/2min) | WiFi RSSI updates too slow for smooth proximity pulsing | Use WiFi for coarse detect; rely on BLE for proximity. Document limitation. |
| BLE devices with empty/null names | Can't substring match unnamed devices | Filter out; show count of unnamed devices as info |
| RSSI jitter (fluctuates ±10 dBm) | Pulse rate would jump erratically | Smooth RSSI with exponential moving average (EMA) before mapping to interval |
| Audio latency on some Android devices | Pulse timing feels laggy | Use short pre-rendered WAVs and `audioplayers` media player mode for broader device compatibility |
| Permission denial | App non-functional without BLE/location perms | Clear rationale UI; handle "permanently denied" → open settings |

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
│  └─ announcement_service.dart # Remote announcement fetch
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

## Future Considerations
- If WiFi throttle proves too limiting, consider WiFi as "detect only" (no proximity pulse) with BLE as the proximity channel
- iOS build: WifiScanner returns empty; optional future UX refinement is to hide/disable WiFi-only option on iOS
- Background scanning would require foreground service (Android) or background modes (iOS) — significant complexity, defer
