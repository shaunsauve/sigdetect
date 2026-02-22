# Domain Concepts
<!-- Knowledge needed by any contributor -->

## Core Concepts

- **RSSI (Received Signal Strength Indicator):** Measured in dBm (negative values). Typical BLE range: -30 dBm (very close) to -100 dBm (barely detectable). WiFi similar. The proximity beep maps RSSI to pulse interval.
- **BLE Scanning:** Bluetooth Low Energy devices broadcast advertisement packets. The scanner reads device name and RSSI without pairing. No root required on Android or iOS.
- **WiFi Scanning:** Android's `WifiManager.getScanResults()` returns nearby APs with SSID and RSSI. No root required. Throttled to ~4 scans per 2 minutes on Android 9+. Not available on iOS.
- **Substring Matching:** User enters partial name (e.g. "Office" matches "Office-AP-3F"). Case-insensitive match against device/AP advertised name.

## Technology Stack

- **Framework:** Flutter (Dart) — cross-platform, Android-first, iOS later
- **BLE:** `flutter_blue_plus` — mature BLE scanning, RSSI, no pairing needed
- **WiFi:** `wifi_scan` — Android WiFi AP scanning (Android only, no iOS equivalent)
- **Audio:** `audioplayers` with bundled WAV assets for discovery/loss/pulse, plus haptic feedback
- **Local persistence:** `shared_preferences` for query/history and announcement cache
- **Optional network utility:** `http` for best-effort announcement retrieval (not required for scanning)
- **IDE:** Android Studio with Flutter plugin
- **Initial target:** Android (has both WiFi + BLE); iOS future phase (BLE only)

## Terminology

- **Discovery tone:** Short audio cue when a matched device first appears in scan results
- **Loss tone:** Inverse audio cue when a previously-found device disappears from scan results
- **Proximity pulse:** Repeating beep whose interval decreases (speeds up) as RSSI increases (signal stronger / device closer)
- **Scan cycle:** One pass of BLE and/or WiFi scanning; results compared against active substring filter

## How It Works

1. User enters substring → app starts continuous BLE scan (+ WiFi scan on Android)
2. Each scan cycle: filter results by substring match on device name
3. If match found: show device name + RSSI; play discovery tone on first detection
4. If speaker toggle on: map RSSI to pulse interval and beep continuously
5. If match lost (was found, now gone): play loss tone
6. User taps back → stops scanning → enters new substring
