# sigdetect

Find nearby wireless devices by name and home in on them using audio proximity feedback, like a metal detector for Wi-Fi and Bluetooth.

**Project site:** <https://snowcreeksoftware.com/sigdetect>

## Quick Start

    flutter pub get
    flutter run          # Requires connected Android device or emulator

## Install

- **Android** — the app ships as a release APK. Download it from the project
  site (<https://snowcreeksoftware.com/sigdetect>) and install it on your device
  (Android asks you to allow installs from that source the first time), or build
  it yourself with `flutter build apk --release`.
- **iOS** — not published yet. iOS builds are experimental and cannot scan
  Wi-Fi networks; the release is Android-first.

Bluetooth and Wi-Fi scanning need real hardware — an emulator or a simulator
sees no BLE devices.

## Setup & Installation

Requires:
- Flutter 3.38+ / Dart 3.10+
- Android Studio with Android SDK
- Physical Android device recommended (BLE scanning doesn't work on emulator)

## How to Run

    flutter run                   # Debug on connected device
    flutter build apk --release   # Build release APK

## How to Test

    flutter test

## Privacy

sigdetect is local-first. Scanning happens entirely on the device: your search
terms, the devices you scan and their signal strengths never leave it. There is
no account and no server.

The app makes one narrow request at launch — a check for announcements from the
project's own site — and, only if you turn analytics on, an anonymous install
token (app version, platform, launch count, language, and rough counts of what you
have saved). The consent prompt on first launch says so and the choice is yours.
See [PRIVACY.md](PRIVACY.md) for the full policy.

## Notes

- Scanning is local and works offline. The only network use is the launch-time
  announcement check, plus an anonymous install token if you turn analytics on.
  Analytics are off by default.
  No third-party tracking of any kind.
- Bluetooth, Wi-Fi and location permissions are requested only because Android
  requires them before an app can enumerate nearby radio devices.
- `CHANGELOG.md` records what changed in each release; `LICENSE` is the MIT
  licence the code is published under.

## Project Structure

```
sigdetect/
├─ lib/
│  ├─ main.dart                    # App entry, Provider setup
│  ├─ models/
│  │  ├─ scanned_device.dart       # ScannedDevice, DeviceSource, ScanType, AppMode
│  │  ├─ match_result.dart         # MatchResult (matched, discovered, lost)
│  │  └─ search_entry.dart         # Local search history entry
│  ├─ services/
│  │  ├─ ble_scanner.dart          # BLE scanning via flutter_blue_plus
│  │  ├─ wifi_scanner.dart         # Wi-Fi scanning via wifi_scan (Android only)
│  │  ├─ match_engine.dart         # Substring filter + discovery/loss detection
│  │  ├─ audio_engine.dart         # Discovery/loss/pulse audio + haptics
│  │  ├─ permission_handler.dart   # Runtime permission requests
│  │  └─ search_history.dart       # SharedPreferences-backed recent queries
│  ├─ state/
│  │  └─ app_state.dart            # ChangeNotifier central state
│  └─ ui/
│     ├─ scan_screen.dart          # Single screen (input + results states)
│     └─ widgets/
│        ├─ signal_indicator.dart  # RSSI visual bar
│        └─ device_tile.dart       # Matched device row
├─ assets/tones/                   # Audio assets (M2)
├─ test/                           # Flutter tests
├─ docs/                           # Project documentation
│  ├─ VISION.md                    # Product goals, epics, use cases
│  ├─ PROJECT.md                   # Milestones and current focus
│  ├─ REQUIREMENTS.md              # F001–F019, F020–F024, N001–N006
│  ├─ ARCHITECTURE.md              # System design and decisions
│  ├─ CONCEPTS.md                  # Domain knowledge (RSSI, BLE, WiFi)
│  └─ TODO.md                      # Current task and backlog
├─ AGENTS.md                       # Skill library entry point
├─ CLAUDE.md                       # → AGENTS.md
├─ GEMINI.md                       # → AGENTS.md
└─ CODEX.md                        # → AGENTS.md
```

## Current Focus
See docs/TODO.md for active tasks.
