# Changelog

All notable changes to sigdetect are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-23

First public release of sigdetect — version 1.0.0, build 120.

### Added

- **BLE scanning by name** — nearby Bluetooth devices are enumerated, matched
  against the search text you type, and listed with their signal strength.
- **Wi-Fi scanning by name** — nearby Wi-Fi networks are enumerated and matched
  the same way (Android only; iOS does not expose Wi-Fi scan results).
- **Proximity audio feedback** — a metal-detector-style audio cue that tracks
  the strongest signal as you move, so you can home in on a device without
  looking at the screen.
- **Discovery and loss tones** — a distinct tone when a device is first found
  and another when it drops out of range, so you hear a device arrive and
  leave without watching the list.
- **Local search history** — recent search strings are remembered on the device
  so you can pick them back up from the search field.
- **Basic and Proximity modes** — swipe between a pass/fail detection view and
  a live tracking view, with per-mode configuration.
- **Local configuration import and export** — settings can be saved to, and
  loaded from, a JSON file on the device.

### Changed

- The app is now **local-first**: no account, no server, no telemetry, no
  third-party analytics. Scanning works entirely offline; the app makes one
  launch-time check for announcements, plus an optional anonymous install token
  — see [PRIVACY.md](PRIVACY.md).

### Removed

- The remote announcement fetch and its startup dialog. Nothing is fetched,
  posted or phoned home any more, and the Android release build no longer
  requests the `INTERNET` permission.
- The hidden BLE debug control panel (long-press on the version label). The
  shipped app is a single screen.

### Notes

- Android-first release. The iOS build is not published yet and cannot scan
  Wi-Fi networks.
- Licensed under the MIT licence — see [LICENSE](LICENSE).
- Project site: <https://snowcreeksoftware.com/sigdetect>
