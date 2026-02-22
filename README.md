# sigdetect

Find nearby wireless devices by name and home in on them using audio proximity feedback, like a metal detector for WiFi and Bluetooth.

## Quick Start

    flutter pub get
    flutter run          # Requires connected Android device or emulator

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

## Notes

- Core scanning/proximity features are local-first and work offline.
- The app may perform an optional network request to retrieve announcement content for About/startup surfaces (with cache fallback).

## Project Structure

```
sigdetect/
├─ lib/
│  ├─ main.dart                    # App entry, Provider setup
│  ├─ models/
│  │  ├─ scanned_device.dart       # ScannedDevice, DeviceSource, ScanType, AppMode
│  │  ├─ match_result.dart         # MatchResult (matched, discovered, lost)
│  │  ├─ search_entry.dart         # Local search history entry
│  │  └─ announcement.dart         # Announcement payload model
│  ├─ services/
│  │  ├─ ble_scanner.dart          # BLE scanning via flutter_blue_plus
│  │  ├─ wifi_scanner.dart         # WiFi scanning via wifi_scan (Android only)
│  │  ├─ match_engine.dart         # Substring filter + discovery/loss detection
│  │  ├─ audio_engine.dart         # Discovery/loss/pulse audio + haptics
│  │  ├─ permission_handler.dart   # Runtime permission requests
│  │  ├─ search_history.dart       # SharedPreferences-backed recent queries
│  │  └─ announcement_service.dart # Optional remote announcement fetch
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
