# Privacy Policy — sigdetect

**Effective date: 2026-12-23**

sigdetect is a wireless device scanner. It finds nearby Bluetooth (BLE) and
Wi-Fi devices by name and gives you audio cues to home in on them — like a
metal detector for the radio world.

The short version: **sigdetect does not collect, transmit, store or share any
personal data.** Everything the app does happens on your device.

---

## What sigdetect does not collect

- **No personal data.** sigdetect does not collect your name, email address,
  phone number, contacts, photos, files, or anything else that identifies you.
- **No device identifiers.** No install ID, no advertising ID, no serial
  number, no device model, no OS version and no manufacturer are read or sent
  anywhere.
- **No location data.** GPS coordinates are never requested, read or
  transmitted.
- **No network names and no search terms.** The Wi-Fi network names (SSID and
  BSSID), Bluetooth device names and the search strings you type are compared
  against the radio results **on the device**, and they are never sent off it.
- **No usage analytics.** There are no crash reports, no telemetry, no funnel
  tracking and no third-party analytics SDKs.

## No account, no server, no network requests

sigdetect has no account, no sign-in, no email address and no server component.
The app makes **no network requests** of any kind: it has no internet access at
all, and the shipped Android build does not carry the `INTERNET` permission, so
it cannot open a socket even by accident. There is nothing to opt out of,
because nothing is ever sent.

## Everything happens on your device

Scanning runs entirely on your phone. BLE advertisements and Wi-Fi scan results
are read from the radio, filtered against the search text you typed, and shown
to you — and to nobody else. The audio feedback, the discovery and loss tones,
the signal strength readouts and the match list are all computed on the device
from that data, in real time, with no round trip to any server.

The app works fully offline, with the radio on or with no connectivity at all.

## What is stored on the device

Only two kinds of things, both in the app's own private storage on your device:

- **Recent search strings** (your local search history) and the settings that
  go with them, such as speaker on/off, chosen modes and signal thresholds.
- Nothing else. No scan results are written to disk.

This data never leaves the device. It disappears when you clear the app's data
in system settings or uninstall the app. sigdetect provides no way to export or
sync it, because there is nothing to sync it to.

## Permissions, and why they are needed

sigdetect needs Bluetooth, Wi-Fi and location permissions — and only these
three — because modern Android will not let an app enumerate nearby radio
devices without them:

| Permission | Why sigdetect needs it |
|---|---|
| Bluetooth scan (and nearby Bluetooth devices) | To read the names of nearby BLE devices so you can search them by name. |
| Nearby Wi-Fi devices / Wi-Fi state | To read the names of nearby Wi-Fi networks so you can search them by name. |
| Location (fine location) | Android requires a location permission before any app can enumerate nearby Wi-Fi or BLE devices. sigdetect never reads, displays or transmits a GPS position — it is used only to unlock the radio scan. |

The app does not request any other permission: no camera, no microphone, no
contacts, no storage, no phone state.

## Children

sigdetect is a general-audience utility and collects nothing from anyone,
including children.

## Third parties

There are none. sigdetect ships no advertising SDK, no analytics SDK and no
attribution or tracking code of any kind, so no data is shared with third
parties — because there is no data to share.

## Changes to this policy

If a future version of sigdetect ever changed this policy, it would need a
reason to: the app has no mechanism to collect anything, so a change in what it
collects would require adding that mechanism first. This document is the
authoritative statement of what the app does with your data.

## Questions

The project lives at <https://snowcreeksoftware.com/sigdetect>. Questions about this
policy or the code that backs it are best raised in the project's issue tracker.

---

*Licensed under the MIT licence — see [LICENSE](LICENSE).*
