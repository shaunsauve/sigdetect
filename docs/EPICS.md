# Epics

<!-- pm-owned. Each epic: intent, why-chain, done-means (a POINTER to the A# criteria
     that prove it — not a second prose description of the same outcome), priority,
     stream tag, readiness. Epics decompose DOWN into docs/TODO.md tasks. -->

## E8: Public Release — Unbranded Generic Edition

**Intent.** A stranger can find the app, install it on their own Android phone, and run
it — under a name they can trust, with an icon that is not Flutter's logo, and with
nothing leaving their device. It stays what it has always been: find a wireless device
by name and home in on it by ear.

**Why-chain.**

- *Why this, why now:* the core has been finished for three milestones (M1–M3) and then
  parked; every task still open is release plumbing. The owner now holds the rights to
  release it publicly.
- *Why now and not later:* the Play package id, the `applicationId` and the upload
  signing key are cheapest to set before the first public build; the icon, the store
  listing and the domain are editable only before review.
- *What user/vision intent it serves:* VISION's North Star becomes reachable by anyone
  rather than only by the owner. It answers VISION's own open question — the "Free /
  Generic Edition" — in the affirmative, and settles VISION's "50/50" bet on
  distribution in favour of shipping.
- *What it deliberately does not serve:* the White-Label / Commercial distribution model
  and the Freeloadr content backend (E6, E7, F025–F036) were **never built** — there
  is no `lib/config/brand.dart`, no `content_service.dart`, no `freeloadr/` tree in any
  commit on any branch. A public unbranded release therefore has no brand system to
  strip; it has one never-wired announcement hook to remove. See *Superseded* below.

**Done means.** A1–A12 in `docs/ACCEPTANCE.md`.

**Priority.** 1 — the only open initiative.

**Stream.** `release` — one writer at a time across `lib/`, `test/`, `android/`, `ios/`
and the repo's root metadata.

**Readiness.** Drivable. Every blocker below is in-repo; none needs a product decision
from the owner beyond the two calls recorded under *Assumptions*.

**Superseded for this release path.** E6 (White-Label / Brand System) and E7 (Freeloadr
Deployment) are not built and are not to be built for E8. F025–F036 stay in
`docs/REQUIREMENTS.md` as the record of the intended commercial path; E8 does not
implement them and does not remove them from the requirements. F022–F024 (announcement
payload) are implemented only as the never-wired hook described below.

**Assumptions recorded — the calls pm made, each open to veto.**

1. **Android-first public release; iOS follows.** iOS cannot scan WiFi (CONCEPTS.md), so
   the app's second headline capability is absent there, and this machine has no Apple
   team or certificate. Adding the missing iOS Bluetooth usage string now keeps a later
   iOS submission cheap and costs one line.
2. **The announcement/telemetry path is removed rather than pointed at a real backend.**
   Its endpoint is the placeholder `https://example.com/api/announcement`; the content
   service it belongs with was never built; and its payload carries GPS coordinates,
   WiFi SSID and BSSID, device model and the user's own search queries. A public build
   that posts those is indefensible, and making the feature real would mean building a
   backend to ship a feature that has never worked. Removing it also removes the
   `INTERNET` permission, and with it the `http`, `flutter_html`, `geolocator` and
   `network_info_plus` dependencies. `device_info_plus` **stays** — `wifi_scanner.dart`
   and `app_state.dart` use it for Android SDK-level logic, not telemetry.
3. **The name stays `sigdetect`.** The evidence is in *Naming* below. The Play package id, the
   `applicationId` and the git remote are already bound to it; the app stores are
   clear; and the name describes what the app does. A rename would cost a new
   permanent package id and a broken remote to solve a risk that is not measured.

**Naming — the research behind assumption 3.** Measured 2026-12-23.

| Surface | Result |
|---|---|
| Google Play | No app named SigDetect. `com.sigdetect.sigdetect` → 404, so the package id is free. |
| Apple App Store | No app named SigDetect (search returns unrelated fuzzy matches). |
| `sigdetect.com` | **Taken.** Registered at IONOS 2026-06-30, parked on a default page. Not the owner's. |
| `sigdetect.app` `.dev` `.io` `.net` `.org` `.tech` `.sh` | **Available** — confirmed against each registry's own authoritative RDAP endpoint (404 = unregistered) and whois, not inferred from absent DNS. |
| PyPI | `sigdetect` taken — v0.5.5, "Signature detection and role attribution for PDFs", MIT. Different problem domain. |
| npm, Homebrew, RubyGems | Free. |
| GitHub | `shaunsauve/sigdetect` is the owner's own, still private. Others are unrelated, plus `mcp-sigdetect` (SDR signal analysis). |
| SigDetect Technologies (Pty) Ltd | **Operating company**, South Africa — industrial visual and audible *signalling* systems, at `sigdetect.co.za`. Adjacent word-space, different market and product class. |
| USPTO / WIPO / EUIPO / CIPO registries | **Not measured.** Every registry either rejects automated requests or renders its results only through an interactive session this environment cannot complete. |

**Blockers this epic must clear.** All measured, none estimated.

- **The announcement hook phones home.** `lib/services/announcement_service.dart` POSTs
  install id, invocation count, the user's search queries, OS version, device model and
  manufacturer, GPS latitude/longitude and WiFi SSID/BSSID to `example.com`, on every
  launch, in release builds as well as debug. The app's own `README.md` describes this
  as an *optional* network request for announcement content.
- **The release signing key does not exist.** `android/app/build.gradle.kts` signs the
  release build with the debug key; there is no keystore and no `key.properties`.
- **The test suite is red.** `flutter test` → 5 passed, 3 failed. `widget_test.dart`
  asserts UI text that no longer exists and drives a real BLE stack on the test
  platform; `announcement_integration_test.dart` needs a live local server.
- **iOS is missing `NSBluetoothAlwaysUsageDescription`** — a hard rejection on iOS.
- **The app icon is Flutter's default logo** in every mipmap and in the iOS asset set.
- **The repository has no `LICENSE`, no `PRIVACY.md`, no `CHANGELOG.md`, and no CI.**
  It is also private on GitHub.
- **A debug screen is reachable from the shipped UI** — `ble_test_screen.dart` is
  pushed from `scan_screen.dart`.

---

## E9: House style, announcements, analytics and brand panel

**Intent.** sigdetect is laid out the way the operator's other products are laid out —
`freeloadr/<site>/pubs/<pub>/` for the published tree, `website/` for the pub root,
`.freeloadr/config.json` for the binding, `docs/brand/` for the mark — and it carries
the two server-driven features those products carry: announcements the operator can
push without an app release, and an opt-in analytics ping riding the same request.

**Why-chain.**

- *Why this, why now:* E8 made the app publicly releasable; it did not make it
  *house style*. The two sibling repos (freeloadr, onyx-tasks) share a layout and a
  wire protocol, and sigdetect is now a third product in that family. A stranger who
  knows one of them should find the other recognisable, and the operator should be
  able to push an announcement to all of them the same way.
- *What user/vision intent it serves:* VISION's distribution model is white-label
  builds of one app; this makes the *operator's own* build of it a first-class product
  on the operator's own site, with the same announcement and analytics machinery.
- *Why now and not later:* the announcement function is a Go module that must
  cross-compile against the freeloadr SDK by relative path
  (`../../../../../../../freeloadr/sdk`), so it only builds while the two repos are
  siblings under one parent. Deferring it risks the layout being frozen without it.

**Done means.** A1–A9 in `docs/ACCEPTANCE.md` (E9 section).

**Priority.** 2 — runs after E8; E8's public release is the prerequisite.

**Stream.** `release` — same stream as E8, continuing on the same branch.

**Readiness.** Drivable. Every piece is either in-repo or reachable over the
operator's own infrastructure.

**What the reference repos establish (measured 2026-12-24).**

| Concern | freeloadr / onyx-tasks pattern | What sigdetect does |
|---|---|---|
| Pub tree | `freeloadr/<site>/pubs/<pub>/` holds the published files, with a `PUBLISHING.md` runbook beside them | Mirror it, so `sigdetect` sits where the operator expects |
| Binding | `.freeloadr/config.json` — one binding per pub: name, path, root | Already done: `sigdetect` → `/sigdetect`, root `website` |
| Announcements | a Go function at `website/functions/latest_announcement/`, `//go:embed`-ing `announcements/*.html`, served at `/<pub>/fn/latest_announcement` | Same shape; the engine already serves onyx-tasks' function (HTTP 200, verified) |
| Analytics | the announcement request carries `X-Install-Token`; the engine captures it (`install_ping.go`, present in the deployed engine) into the `app_pings` collection | Same; **opt-in only**, and the token carries counters, never the user's searches |
| Brand | `docs/brand/` — `README.md`, `tokens.json` (geometry + colour + forbidden modifications), `vector/` (six SVG surfaces), `contact-sheet.png` | Same, with sigdetect's own mark |
| Landing page | a `website/pages/` pub served on the site, linked from the site homepage and the more-apps listing | Already published at `https://snowcreeksoftware.com/sigdetect`; needs the logo, tiles and copy aligned with the final mark |

**Three findings that change the plan.**

1. **The deployed engine is 115 commits behind source and lacks the site-branding
   route** (`POST /admin/sites/{site}/identity/blobs`, added in `392e7ba`). The
   `snowcreeksoftware` workspace push fails with `upload branding HTTP 404` — a
   pre-existing failure, reproducible with the operator's tree unmodified. The
   `sigdetect` workspace pushes because it declares no branding, so it was unaffected.
   Publishing the site's home and more-apps tiles therefore needs the engine
   redeployed (`freeloadr nas deploy`), which is the operator's call.
2. **Announcements do not need the plugin.** The plugin install command also landed
   after the deployed engine, but onyx-tasks' announcement function is a *hand-written
   Go function* in its pub and the deployed engine already serves it at
   `/onyx-tasks/fn/latest_announcement` (HTTP 200, verified). sigdetect takes the
   same route, so the announcement and analytics work lands without an engine change.
3. **A binding workspace deploys functions from its binding root, not the legacy pub
   tree.** The onyx-tasks checkout carries the function in *both*
   `website/functions/` and `freeloader/<site>/pubs/<pub>/functions/`, identically —
   and only the first is ever deployed. The older tree is a stale duplicate, and
   copying that arrangement would have shipped a function nothing deploys. sigdetect
   keeps one copy, at `website/functions/latest_announcement/`, which is where
   `deployLayout` reads it from.

**Assumptions recorded.**

4. **The announcement analytics is opt-in and carries counters, not the user's
   searches.** ADR-001's token carries install id, platform, app version, build,
   opt-in, OS major, locale, launch count, days since install, and two generic
   counters. It must not carry the search strings: the removed E8-T1 telemetry did
   exactly that, and shipping it again under a new name would defeat the reason it
   was removed.
   *Consequence for E8:* the `INTERNET` permission comes back for this and only
   this, which **supersedes E8's criterion A2** ("the shipped APK requests no
   INTERNET permission"). A2 must be restated as "requests INTERNET, used only
   for the announcement fetch and the opt-in analytics ping". qa owns
   `docs/ACCEPTANCE.md` and re-grades it; the release decision that followed from
   A2 — shipping with no network capability at all — is deliberately reversed
   here, and the app's own privacy claim ("collects nothing") is narrowed to what
   it now does.
5. **The site identity is the operator's, not sigdetect's.** `snowcreeksoftware.com`
   stays the canonical site for all three products, as it is for onyx-tasks and
   minion. sigdetect gets its own pub and its own page under it.

---

## E10: Play Store listing

**Intent.** The GitHub release exists and the app is installable, but it is not
*distributed*. This is the listing a person sees before they install: the
graphics, the copy, and the answers Play's Data Safety form demands — written
down so the answers are decided rather than improvised at the console.

**Why-chain.**

- *Why this, why now:* E9 finished the app and the release; nothing since has put
  it in front of anyone who has not already found the repository.
- *What it serves:* the same distribution model as the website, one step
  further out — the listing is the shop window, and it has to carry the same
  promise the privacy policy makes.
- *Why the assets are checked by script:* Play rejects a feature graphic that
  carries an alpha channel, and it rejects a screenshot outside 16:9..9:16.
  The site's own screenshots are 800x1600 — 1:2, and therefore invalid. A
  rejection costs a review cycle, so the rule is a measurement, not a checklist.

**Done.**

- `public/store/` holds the icon, the feature graphic and three screenshots, all
  checked by `bin/check_store_assets.py` against Play's own numbers.
- The feature graphic is built by `bin/build_feature_graphic.py`, which imports
  the brand generator, so the mark's geometry is never retyped.
- `docs/PLAY-LISTING.md` answers every console field, including the Data
  Safety form and the content rating, and records why where the answer is not
  obvious.

**Not done, and why.**

- **Nothing has been submitted.** The AAB is built and signed; the Play Console
  app does not exist yet, and creating it needs the operator's Google account.
- **The listing's Data Safety answers are an assertion about code that a human
  wrote.** They are accurate against the tree as it stands — the token's fields
  were traced, field by field — but Play's review is the real check.
