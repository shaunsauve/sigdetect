# Play Store Submission Guide

The copy-and-paste source for the Play Console. Every field is answered here,
and the reason is recorded where the answer is not obvious.

**This app is published under the same Snow Creek Software developer account as
the sibling product.** That is a decision, not an accident: see § *Package
identity* below.

- Developer account: Snow Creek Software — `8545151346145845523`
- Console: `https://play.google.com/console/u/0/developers/8545151346145845523`
- The sibling app on that account: `4974102856073444420` (`com.snowcreeksoftware.onyxtasks`)

---

## App Details

| Field | Value |
|-------|-------|
| **App name** | sigdetect |
| **Package name** (`applicationId`) | `com.snowcreeksoftware.sigdetect` |
| **Short description** | Find nearby WiFi and Bluetooth devices by name, and home in on them by ear |
| **Category** | Tools |
| **Content rating** | Everyone |
| **Price** | Free |
| **Privacy policy** | `https://snowcreeksoftware.com/sigdetect/privacy.html` |

### Why the package identity is `com.snowcreeksoftware.sigdetect`

It was `com.sigdetect.sigdetect`. That claims the reverse-domain namespace of
**sigdetect.com** — a domain the operator does not own, and one registered and
parked by somebody else. An application id that reads as first-party for a
domain you do not control is the strongest impersonation signal a submission
can carry.

The sibling product had exactly this problem: `com.obsidian.tasks` claimed
Obsidian.md's own namespace, which reads as Obsidian speaking. Its fix was the
same shape as this one — move onto a Snow Creek id before the first upload,
because **Play freezes `applicationId` at first publish and there is no rename
path after that.** A draft under an interim id was created and had to be
deleted and recreated once already; the rule is to get the id right the first
time.

Two things follow, and they are worth knowing before touching the id:

- **App-private storage moves with it.** `/data/data/<applicationId>/` changes,
  so an install from the v1.0.0 GitHub release APK — published under the old id
  — is orphaned rather than upgraded. That release is not replaced; this id is
  the one that goes to Play.
- **`testApplicationId` is derived**, not declared: AGP makes it
  `applicationId + ".test"`.

The Android `namespace` stays `com.sigdetect.sigdetect`, and so does the
Kotlin package. `namespace` is internal — it names classes inside the APK and
never leaves it. The identity that leaves the device is `applicationId`, and
that is the one that matters.

### Why the category is Tools and not Utilities

Play's Utilities category is dominated by cleaners and battery tools.
sigdetect is an instrument.

### Why the content rating is Everyone

The app has no ads, no purchases, no user-to-user contact, and no content that
needs to be age-gated. It is a general-audience utility.

---

## Full Description

```
Find nearby wireless devices by name — and home in on them by ear.

sigdetect turns your phone into a signal detector for WiFi and Bluetooth. Type
part of a device name, start scanning, and walk towards it. The beep quickens
as the signal gets stronger, so you can follow a signal you cannot see. It
works like a metal detector for the wireless world.

WHAT IT DOES
• Scans Bluetooth Low Energy and WiFi access points side by side.
• Matches on part of a name — type Office and it finds Office-AP-3F.
• Shows a signal-strength reading for every match, with discovery and loss
  tones as devices appear and disappear.
• Works in two modes. Basic shows everything it finds. Proximity narrows to the
  match and follows it, so the tone becomes a real instrument.
• Remembers your recent searches, so you can pick one again.

PRIVACY
sigdetect is local-first. Scanning happens entirely on your phone: your search
terms, the names of the devices you scan and their signal strengths never leave
it. There is no account, no sign-in, and no third-party analytics.

The app makes one narrow request at launch — a check for announcements from the
project's own site — and, only if you turn analytics on, an anonymous install
token: the app version, the platform, your language, launch count, and rough
counts of what you have saved. It is a random ID minted on first launch, not
derived from your phone. Analytics are off by default: the consent prompt on
first launch opens unticked and says so plainly, and you can change your mind
in the settings.

Read the full policy: https://snowcreeksoftware.com/sigdetect/privacy.html

OPEN SOURCE
sigdetect is MIT licensed and the whole source is on GitHub. Every byte that
ships is in the repository.

https://github.com/shaunsauve/sigdetect

NOTES
Android asks for Bluetooth, location and WiFi state because that is what
Android requires before an app can enumerate nearby radio devices. sigdetect
needs them for scanning and for nothing else.

WiFi scanning is Android-only for now. On iOS the app scans Bluetooth.
```

---

## Permissions — a declaration form IS required

The sibling product declares no storage permission and so has no declaration
form to submit. **sigdetect does**, because it requests location, and Play
requires a Permissions Declaration Form for sensitive permissions.

| Permission | Why it is earned |
|---|---|
| `INTERNET` | The announcement check, and the opt-in install token that rides along on the same request. No file content, no search terms, no device identifiers are ever transmitted. |
| `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` | Enumerating nearby Bluetooth Low Energy devices. Android requires the runtime permission for this. |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | Android requires a location permission before an app may read WiFi scan results or enumerate Bluetooth beacons. sigdetect uses it for that and for nothing else — **no coordinate is ever transmitted or stored**. |
| `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE` | Reading the current WiFi state and starting a scan. |

**The location justification to paste:**

> sigdetect uses the location permission only because Android requires it
> before an app may read WiFi scan results or discover nearby Bluetooth
> beacons. The permission is requested at runtime, in context, when the user
> starts a scan. sigdetect does not use the location permission for anything
> else: it does not read the device's location, it does not place a map, and it
> does not transmit or store a coordinate of any kind. The Bluetooth and WiFi
> results it collects are filtered against the search text the user typed and
> displayed on the device.

> The app **does** collect location information? No. The app **does** share
> location information? No.

The release manifest is the source of truth for this list. It is built by the
release build and can be read back with:

```
~/Library/Android/sdk/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

---

## Data Safety Form

> The app collects data. One HTTPS request on each cold start, to the
> developer's own server, checking for a new announcement. Telemetry rides on
> that request in an `X-Install-Token` header — there is no separate analytics
> call and no third-party SDK.

**Always sent, regardless of the consent setting:**

| Field | What it is |
|---|---|
| `install_id` | A random UUID minted on the device. **Not** a hardware id, **not** an advertising id, not tied to any account. |
| `platform`, `app_version`, `build` | Constants for the build. |
| `opt_in` | Whether the fields below are included. |

**Sent only while analytics consent is on:** `os_major`, `locale`,
`launch_count`, `days_since_install`, `list_count`, `task_count`.

`list_count` and `task_count` are **counts derived from what is on the
device** — how many saved searches, how many matched devices. No query text, no
device name, no file content is ever transmitted.

### The answers to give the Console

| Question | Answer |
|---|---|
| Does your app collect or share user data? | **Yes — collected, not shared.** |
| Data type | **Device or other IDs** (`install_id`); **App activity / other app performance data** (the opt-in tier). |
| Required or optional? | `install_id` is **Required** — it is sent on every cold start regardless of the consent toggle. The remaining fields are **Optional**. |
| Purpose | App functionality (announcements) and Analytics. |
| Encrypted in transit? | **Yes — HTTPS.** |
| Can users request deletion? | **No** — there is no mechanism today. Answer honestly; do not claim otherwise. |
| Location, contacts, call logs, SMS, photos, files, audio, health, messages, calendar, web browsing | No. |
| Advertising ID, crash logs, diagnostics | No. There is no crash reporter and no diagnostics SDK. |

Two things to know before answering, because they are the two answers a
reviewer is most likely to test against actual behaviour:

1. **`install_id` is declared Required and non-deletable.** Both are true
   today. It is a random UUID in the app's own storage; uninstalling clears it
   and a reinstall mints a new one, so two installs cannot be linked. But
   uninstalling is not a *request* mechanism, and the Console's question is
   whether one exists. There is none, so the answer is No.
2. **The opt-in tier is off until someone turns it on.** The consent prompt
   opens **unticked**, and dismissing it records the refusal rather than
   postponing the question — so the extended fields are not sent unless
   someone actively turns them on. This is what makes "Optional" literally
   true, and it is the same rule the sibling product settled on, for the same
   two reasons: a box that opens ticked is a decision the user never made, and
   a prompt that returns every launch is a nag. The change is in
   `lib/services/announcement_store.dart` (the default) and
   `lib/ui/scan_screen.dart` (the dismissal path), and it is pinned by
   `test/consent_test.dart`.

---

## The listing assets

| Slot | File | Size |
|---|---|---|
| App icon | `public/store/play-icon-512.png` | 512 × 512 PNG |
| Feature graphic | `public/store/play-feature-graphic.png` | 1024 × 500 PNG |
| Screenshot 1 | `assets/screenshots/annotated/proximity_match.png` | 1080 × 1920 |
| Screenshot 2 | `assets/screenshots/annotated/configuration.png` | 1080 × 1920 |
| Screenshot 3 | `assets/screenshots/annotated/privacy_promise.png` | 1080 × 1920 |

They are **built, not hand-made**, by a pipeline that mirrors the sibling
product's:

```
assets/screenshots/raw/       emulator captures, chrome removed
assets/screenshots/framed/    the same captures in a phone frame
assets/screenshots/annotated/ 1080x1920 pages: title, subtitle, framed phone
```

`frame_screenshots.py` and `annotate_for_store.py` do the second and third
stages, and `redraw_device_name.py` does the one thing that is not the app's
own pixels:

> The emulator's virtual WiFi access point is always called `AndroidWifi`. A
> store screenshot that says so is telling the reader the picture came from a
> test rig. The access point's name and the query that matched it are redrawn
> — to `Nursery-5G` and `Nursery`, which are the same width as the originals
> to within three pixels, so nothing around them moves. **Nothing about the
> app's behaviour is altered.** The signal readings, the badges, the counters
> and the background are the app's own pixels.

The Bluetooth counter reads `0/0 devices` in every capture, because the
emulator has no Bluetooth radio. That is left visible rather than hidden.

`python3 bin/check_store_assets.py` checks all of it against Play's own rules.

---

## Release Checklist

- [ ] Keystore generated and stored securely (never commit to git) — **done**;
      `android/key.properties` points at `android/upload-keystore.jks`, alias
      `upload`, and the file is gitignored.
- [ ] Release bundle builds and is signed — **done**;
      `flutter build appbundle --release` produces
      `build/app/outputs/bundle/release/app-release.aab`, signed with the upload
      key (`META-INF/UPLOAD.RSA`). The build the Play Console gets, with its
      digests so it can be checked rather than trusted:

      | Artifact | Size | sha256 |
      |---|---|---|
      | `app-release.aab` | 43,125,968 | `f1c107757ceabd0bc9e3920b2d7b9ebfb38f3ea060ee24562df78a8b3a47a66f` |
      | `app-release.apk` | 51,729,509 | `a7009df3fc419191449195f6485eb0eda133ca5bd599976530f826953bc6c46c` |

      Both are published on the GitHub release as `sigdetect-1.0.0.aab` and
      `sigdetect-1.0.0.apk`, and both are byte-identical to the builds above.
      The APK reports `com.snowcreeksoftware.sigdetect` and is signed by
      `CN=sigdetect, OU=Release, O=sigdetect, L=NA, ST=NA, C=NA`.
- [ ] **`jarsigner -verify`** on the bundle passes.
- [ ] Play Console app created under `8545151346145845523` for
      `com.snowcreeksoftware.sigdetect`. **Not done — it needs the operator's
      browser.**
- [ ] Custom Play App Signing key uploaded, so Play does not keep a
      Google-generated one across channels. The sibling uploads its own local
      key; do the same here.
- [ ] **PEPK (Play Encrypted Publishing Key) exported** and stored, with the
      encryption public key kept beside it, so the app-signing key can be
      recovered. The sibling keeps `PEPK_ENCRYPTED_ZIP` and
      `PLAY_ENCRYPTION_PUBKEY` in `.env.secrets`.
- [ ] Store listing filled in from the tables above.
- [ ] Content rating questionnaire completed.
- [ ] Data Safety form completed from the table above.
- [ ] Permissions declaration form completed, with the location justification.
- [ ] APK tested on a physical device — **not done**. The BLE half has never
      run on real hardware, and the emulator has no Bluetooth radio.
- [ ] Release published to **Internal testing** first, not production.

## Where the artifacts are

One build, one binary, in three places. All three are byte-identical, so which
one a person uploads or installs does not matter:

| Where | What | For |
|---|---|---|
| `~/Downloads/sigdetect/sigdetect-v1.0.0b123-play.aab` | the app bundle | **the Play upload** — this is the file the Console takes |
| `~/Downloads/sigdetect/sigdetect-v1.0.0b123-rel.apk` | the APK | sideloading, and the build the bundle came from |
| `~/Library/CloudStorage/Dropbox/sigdetect/sigdetect-v1.0.0b123-rel.apk` | the APK | distribution |
| `github.com/shaunsauve/sigdetect/releases/tag/v1.0.0` | both | the public download |

The bundle and the APK carry the same versionCode (123) and the same package
id (`com.snowcreeksoftware.sigdetect`) — they are the same app, and only the
bundle can be uploaded to Play.

The folder names are deliberate. The bundle carries `-play-` so the upload
artifact is unmistakable in a folder that also holds the installable one, and
neither can be confused with the superseded build that briefly sat in another
product's folder.

**One build, one binary.** `bin/send.sh` used to build with
`--no-tree-shake-icons`, which keeps the icon font whole and produces a
*larger* APK for the *same* version code — so the artifact the script dropped
next to the published one differed from it while claiming the same build. The
exception is gone.

## Known blockers

- **Nothing has been submitted.** The bundle is built and signed; the Console
  app does not exist yet.
- **Physical-device validation.** The BLE half is unexercised on real
  hardware. The release notes for the GitHub release say so plainly.
- **`freeloadr nas deploy`** is still owed for the Snow Creek site's tiles. It
  is unrelated to this listing — the sigdetect page and its announcement
  function are already live.
- **Trademark clearance is unmeasured.** The registries refused automated
  access. Nothing in the listing claims a trademark, so it does not block
  submission, but it should be resolved before the name is defended.
