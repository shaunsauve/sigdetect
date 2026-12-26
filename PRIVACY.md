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
- **No usage analytics beyond an opt-in install count.** There are no crash
  reports, no funnel tracking and no third-party analytics SDKs. The one
  optional ping is an anonymous install token, and it is **off until you turn
  it on**.

## No account, no server, and one narrow network request

sigdetect has no account, no sign-in, no email address and no server component.

The app makes **one kind** of network request: a check for announcements, sent to the
project's own site (`snowcreeksoftware.com`). It happens at launch and carries no
personal data. The shipped Android build does carry the `INTERNET` permission,
because that request needs it — so what follows is exactly what that request sends.

Alongside the announcement check, and **only if you leave analytics turned on**, the
app sends an anonymous install token: the app version, the platform, how many times
you have launched it, your language, the OS version, and rough counts of what you
have saved and how many devices you have matched. It is a random ID minted on first
launch, not derived from your phone.

**What never leaves your device:** your search terms, the names of the devices you
scan, their signal strengths, your location, and anything that identifies you or
your phone. Analytics are **off by default**: unless you turn them on, only the
app version and that random install ID are sent, so the developer can count
installs. The consent prompt on first launch states this with the box unticked,
and you can change your mind in the app's settings at any time.

## Everything happens on your device

Scanning runs entirely on your phone. BLE advertisements and Wi-Fi scan results
are read from the radio, filtered against the search text you typed, and shown
to you — and to nobody else. The audio feedback, the discovery and loss tones,
the signal strength readouts and the match list are all computed on the device
from that data, in real time, with no round trip to any server.

Scanning works fully offline, with the radio on or with no connectivity at all.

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

sigdetect is a general-audience utility and is not directed at children. It
collects nothing about anyone, including children: the announcement request
carries no personal data, and the optional install token identifies an app
install, not a person.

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
