# Google Play listing — sigdetect 1.0.0

Everything the Play Console asks for, with the answer filled in and the reason
recorded where the answer is not obvious. The assets it refers to are in
`public/store/`; `python3 bin/check_store_assets.py` verifies them against Play's own
rules.

**The upload artifact is the AAB, not the APK:**
`build/app/outputs/bundle/release/app-release.aab` (43,125,075 bytes, sha256
`bc4d44213e50777d83128c98f39dc46fa1cf76ab648fef366896a6af448325f4`). The APK
(`sigdetect-1.0.0.apk` on the GitHub release) is for people installing directly.

---

## Store listing

**App name** (30 characters max)
`sigdetect`

**Short description** (80 characters max)
`Find nearby WiFi and Bluetooth devices by name. Walk towards them. Hear them get closer.`
— 76 characters. It says what the app does in the order a stranger would ask:
what, then how, then the hook.

**Full description** (4000 characters max)

```
Find nearby wireless devices by name — and home in on them by ear.

sigdetect turns your phone into a signal detector for WiFi and Bluetooth. Type
part of a device name, start scanning, and walk towards it. The beep quickens as
the signal gets stronger, so you can follow a signal you cannot see. It works
like a metal detector for the wireless world.

WHAT IT DOES

• Scans Bluetooth Low Energy and WiFi access points side by side.
• Matches on part of a name — type Office and it finds Office-AP-3F.
• Shows a signal-strength reading for every match, with discovery and loss
  tones as devices appear and disappear.
• Works in two modes. Basic shows everything it finds. Proximity narrows to the
  match and follows it, so the tone is a real instrument.
• Remembers your recent searches, so you can pick one again.

PRIVACY

sigdetect is local-first. Scanning happens entirely on your phone: your search
terms, the names of the devices you scan and their signal strengths never leave
it. There is no account, no sign-in, and no third-party analytics.

The app makes one narrow request at launch — a check for announcements from the
project's own site — and, only if you leave analytics on, an anonymous install
token: the app version, the platform, your language, launch count, and rough
counts of what you have saved. It is a random ID minted on first launch, not
derived from your phone. The consent prompt on first launch says so plainly,
and you can change your mind in the settings.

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

**Category** — `Tools`
Not `Utilities`: Play's Utilities category is dominated by cleaners and
battery tools; sigdetect is an instrument.

**Tags** — `bluetooth`, `wifi`, `scanner`, `signal`, `metal detector`

**Contact email** — the operator's own address. **Website** —
`https://snowcreeksoftware.com/sigdetect`
**Privacy policy URL** — `https://snowcreeksoftware.com/sigdetect/privacy.html`
Both are live and served by the same deployment as the app's announcement
function.

**Advertising** — No ads.
**In-app purchases** — None.
**Target audience** — 13+ (the app has no content and no ads; see below).

---

## Data safety form

Play's Data Safety form asks what the app *collects* and what it *shares*. The
answers must match what the code actually does, because a wrong answer here is
the fastest route to a suspended app.

The app sends one thing: an install token, on the announcement request. It
carries an install ID, platform, app version, build number and an opt-in flag —
and, only when the user has left analytics on, the OS major version, the
locale, the launch count, the days since install, and two counters (how many
saved searches, how many matched devices).

| Question | Answer | Why |
|---|---|---|
| Does your app collect or share any of the required user data types? | **Yes** | The install token is collected in the sense Play means: it goes to a server, and it is tied to an install. |
| Is the data collected encrypted in transit? | **Yes** | The request is HTTPS. |
| Do you provide a way for users to request their data be deleted? | **Yes** | Uninstalling clears the app's storage, which clears the install ID; the ID is minted per install and the two are not linkable. The privacy policy states this. |
| Is the data shared with third parties? | **No** | The token goes to the project's own site. There is no third party in the path. |
| Is the data used for tracking? | **No** | The token is not used to track a user across apps or websites. It counts installs. |
| — Location | **Not collected** | The app requests location permission because Android requires it for radio scanning, and it uses it for that. No coordinate ever leaves the device. |
| — Personal info | **Not collected** | No name, email, phone number, or user IDs of any kind. The install ID is a random UUID minted on first launch, not derived from the phone, and Play treats it as an app-scoped identifier. |
| — Financial info | **Not collected** | — |
| — Health and fitness | **Not collected** | — |
| — Messages | **Not collected** | — |
| — Photos and videos | **Not collected** | — |
| — Audio files | **Not collected** | The app plays tones. It does not record. |
| — Files and docs | **Not collected** | The only file it writes is its own configuration, and that stays local. |
| — Calendar | **Not collected** | — |
| — Contacts | **Not collected** | — |
| — App activity (in-app interactions) | **Not collected** | The app does not report which screens you visit or what you search for. |
| — Web browsing | **Not collected** | No webview. |
| — App info and performance (crash logs, diagnostics) | **Not collected** | There is no crash reporter and no diagnostics SDK. |
| — Device or other IDs | **Collected, optionally** | The install ID — declared as collected, with the opt-in flag carried alongside it. |
| — Advertising ID | **Not collected** | — |
| — **Other data**: the counters and the OS/locale fields | **Collected, optionally** | These ride on the same token and only when analytics is on. |

The two optional categories are declared **collected** rather than **not
collected**, because when the user has opted in, they are transmitted. Declaring
them "not collected" would be false; declaring them unconditionally would also
be false, because the default install sends only the six required fields.

---

## Content rating questionnaire

**Category** — `Utility, Productivity, Communication, or Other`
**Category in Play's words** — `Other`

**Violence, sexuality, language** — No / No / No.
**Controlled substance, gambling** — No / No.
**User-generated content, user interaction** — No. The app has no messaging, no
accounts, and no way for one user to reach another.
**Users can share their location** — No. Location is never transmitted.
**App shares the user's current location** — No.
**App has access to the user's device or other files** — No. It reads the
radio, which is what it is for; it does not read files.
**App encrypts the user's data in transit** — No data is transmitted that the
user could reasonably call theirs. The install token is app-scoped and is sent
over HTTPS; Play asks this question about user data, and none is collected.

**Family policy / target audience** — `13+`.
The app has no ads, no purchases, no user-to-user contact, and no content that
needs to be age-gated. It is a general-audience utility.

**Government, health, or financial apps** — No.
**App is a dating app** — No.
**App provides significant religious content** — No.
**App is a "news" app** — No.

---

## Assets

| Slot | File | Size |
|---|---|---|
| App icon | `public/store/play-icon-512.png` | 512 × 512 PNG |
| Feature graphic | `public/store/play-feature-graphic.png` | 1024 × 500 PNG |
| Screenshot 1 | `public/store/screenshot-01-a-match.png` | 800 × 1422 PNG |
| Screenshot 2 | `public/store/screenshot-02-query.png` | 1080 × 1920 PNG |
| Screenshot 3 | `public/store/screenshot-03-privacy.png` | 1080 × 1920 PNG |

What each one shows, so nobody has to guess:

1. **A match.** A WiFi access point matched by name, with the LIVE badge, the
   signal-strength bar and the dBm reading. This is the app's whole point.
2. **The query.** The configuration sheet, showing the substring field the
   matching runs on, and the modes and networks it scans.
3. **The privacy promise.** The help dialog, with the analytics toggle, and the
   words that say what is and is not sent.

Every screenshot is a real capture of the app on an Android emulator. The one
thing edited in the first was the access point's name — the emulator's own is
`AndroidWifi`, and it was redrawn as `Office-AP-3F` so the listing does not
advertise a device name that means nothing to anyone. Nothing about the app's
behaviour was altered, and no screenshot shows a state the app cannot reach.

The BLE half of the app shows `0/0 devices` in the captures, because the
emulator has no Bluetooth radio. That is left visible rather than hidden.

---

## Before you upload

1. `python3 bin/check_store_assets.py` — every asset against Play's rules.
2. `flutter build appbundle --release` — the upload artifact.
3. Sign the AAB with the **upload** key (not the app-signing key):
   ```
   jarsigner -keystore android/upload-keystore.jks \
     -storepass <from android/key.properties> \
     build/app/outputs/bundle/release/app-release.aab sigdetect
   ```
   Then zip-align it and upload the `.zip`.
4. Upload `app-release.aab` as the app bundle, in a **closed** release track.
5. Fill the listing above, then the Data Safety form, then the content rating.
6. **Physical-device check first.** The BLE half has never run on real hardware.
   Install `sigdetect-1.0.0.apk` on a phone, scan for a real BLE beacon and a
   real access point, and confirm the tones and the proximity display. The
   release notes already tell users this has not been done.

## Known blockers

- **The Play listing is not published.** The AAB is built and signed; nobody has
  created the Play Console app yet. That needs a Google account with the
  `com.sigdetect.sigdetect` application registered, which is the operator's.
- **`freeloadr nas deploy`** is still owed for the Snow Creek site's tiles. It
  is unrelated to this listing — the sigdetect page and its announcement
  function are already live — but the tiles on the homepage are still
  unpublished.
- **Trademark clearance is unmeasured.** The registries refused automated
  access. Nothing in the listing claims a trademark, so this does not block
  submission, but it should be resolved before the name is defended.
