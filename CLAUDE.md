# MeraBiKE

Android app (Flutter) that estimates a motorcycle's real fuel mileage from
partial refuels, without full-tank tests. Started as the owner's personal
app; since Phase 4 it is built as a product for any rider in India. Works
fully offline. Optional sign-in (phone number + SMS code) keeps a cloud copy
of the rider's data. No GPS, no analytics, no ads.

## Working agreement

- Build in phases and STOP after each phase for the owner's review.
  - Phase 1: engine + unit tests, pure Dart. (Approved.)
  - Phase 2: Drift storage, minimal Material 3 UI with dark mode, JSON
    export/import. (Built; the owner moved on without objecting.)
  - Phase 3: the unique core from `docs/competitor-analysis.md`: trend with
    ranges, fuel-grade comparison, ₹/km and spend, reminders, share card,
    "Log refuel" shortcut. (Built; the owner tried it on the phone and asked
    for Phase 4.)
  - Phase 4: "simple, sticky and saved". The app starts empty, like a new
    rider would see it, and uses plain words. Checkpoints are worked out from
    the gauge, a mileage reveal greets each result, and phone sign-in keeps a
    cloud copy. The folder auto-backup and seeded data are gone.
    (Built; the owner then asked for Phase 5.)
  - Phase 5: "a product people love". A design system and every screen
    redesigned, Garage and bike care, milestones, discoveries, a monthly
    report, the WhatsApp share card, a home-screen widget, a theme choice.
    Engine rules unchanged. See `docs/design-direction.md` and
    `docs/phase5-changelog.md`. (Built; the owner reviewed it on 9 Dec 2026
    and asked for the follow-ups in "Phase 5 review changes", released as
    v3. Awaiting review.)
- NEVER run `git commit` or `git push`. The owner commits and pushes
  themselves. Read-only git commands are fine.
- Ask before adding any package. Approved so far: `drift`, `drift_dev`,
  `build_runner`, `path_provider`, `firebase_core`, `firebase_auth`,
  `cloud_firestore`, `flutter_local_notifications`, `timezone`,
  `flutter_timezone` (notifications, approved Dec 2026), plus the standard
  Flutter packages. SQLite for Android
  comes from `sqlite3` 3.x (a Drift dependency; its build hook bundles
  SQLite). `sqlite3_flutter_libs` is end-of-life: don't add it.
- Material widgets come from `package:material_ui/material_ui.dart`: the
  official first-party package that the Flutter 3.50 template adds.
- `lib/engine/` is pure Dart: no Flutter imports, no I/O.
  `test/engine/engine_purity_test.dart` enforces this.
- In the UI every number field is labelled (use `NumberField` in
  `lib/ui/form_fields.dart`). Never accept an unlabelled value.
  `expectAllLabelled` (test/ui/harness.dart) checks every form.
- Riders never see engine words (see "Words riders see").
  `expectPlainWords` checks the main screens.
- The owner's feedback that shaped Phase 4: a first screen must not be a
  crowded text dump or open with a red warning; no jargon; the rider's life
  gets easier, not cluttered. Every new screen is judged against that.
- Raise gaps and doubts with the owner instead of guessing silently.
- Not yet: the mileage-drop diagnostic checklist and per-pump comparison
  (owner said wait).

## Anchor rules (the core of the product; change only with the owner)

- Mileage = distance ÷ fuel consumed. Fuel added equals fuel consumed only
  between two moments when the tank is at the same known level: anchors.
- A CHAIN runs from one anchor to the next anchor at the SAME level.
  - Distance = odometer at end anchor − odometer at start anchor.
  - Litres = sum of the counted fills, each amount ₹ ÷ price ₹/L.
- Intermediate refuels need only amount and date. Odometer and gauge are optional.
- PRE-FILL anchor (gauge bars read BEFORE filling): the start anchor's fill IS
  counted; the end anchor's fill is NOT (it starts the next chain).
- FULL anchor (filled to the neck): the start anchor's fill is NOT counted;
  the end anchor's fill IS counted.
- The owner's anchor: "the moment the second-last bar disappears (1 bar left),
  bike upright." The first run asks which level the rider refuels at
  (default 1 bar); the refuel form says to read the gauge with the bike
  upright; "How MeraBiKE works" explains the rest.
- U is the error of ONE gauge reading: pre-fill default 0.5 L (configurable per
  bike), FULL 0.15 L. A chain has two readings, so chain U = √2 × U.
  Band: low = d ÷ (L + chain U), estimate = d ÷ L, high = d ÷ (L − chain U).
- Confidence comes from total litres in the chain, not the number of refuels:
  < 4 L Low, 4–8 L Medium, > 8 L High.
- Plausibility fence: a closed chain outside the bike model's expected km/L
  range is FLAGGED. Prompts depend on direction:
  - too high → "Missed a refuel?" (add amounts)
  - too low → "Logged a fill twice or a wrong amount?" (edit/delete entries)
  - both also offer "My bike may need attention" (accept) and "Ignore it"
    (discard). Phase 4 reworded the last two from "Bike may need attention"
    and "Discard chain"; pending the owner's review.
- A SERVICE entry (date + odometer + note) ends any open chain without a
  result. Pre-service and post-service results are never averaged together.
- Overall estimate = litres-weighted average of accepted chains since the last
  service, which equals Σdistance ÷ Σlitres.
- Odometer rollover: a drop of more than 90% of the odometer's maximum
  (from its digit count, default 5) is a rollover, not an error.

## Engine decisions (approved in the Phase 1 review)

- `analyzeLog(log, bike, decisions:)` reads the log in list order; storage
  owns the ordering. Dates and odometers are only checked for mistakes.
- `isAnchor` is explicit. An anchor needs an odometer and a level (bars or
  Full); bars and Full are mutually exclusive. A gauge reading on a non-anchor
  is informational only.
- One chain at a time. An anchor at a different level from the open chain
  ends that chain as BROKEN (no result) and starts a new chain at its level.
- Statuses: open; closed (counts, including out-of-range chains the user
  accepted); flagged; discarded; broken (ended with no result: service, level
  change, odometer not increasing, or no fuel counted).
- Accept/discard decisions are keyed by (start anchor id, end anchor id) and
  ignored once the chain's anchors change. The latest decision wins.
- Overall band: back-to-back accepted chains share anchors, so their inner
  reading errors cancel; each unbroken run keeps one chain U (its two outer
  readings). Separate runs combine as √ΣU². Overall confidence uses total litres.
- Band high is null (unbounded) when L ≤ chain U.
- Warnings, not errors: odometer or date going backwards, a reading with more
  digits than the odometer, gauge bars above the bike's count, a fill larger
  than the tank. A rollover is reported as information.

## Words riders see (Phase 4)

The engine keeps its precise terms; the UI (`lib/ui/format.dart`) maps them:

| Engine | Rider sees |
|---|---|
| anchor | checkpoint (a refuel at the rider's usual gauge level) |
| chain | measurement |
| band | range, e.g. "40.6–54.9 km/L" |
| confidence Low / Medium / High | accuracy Rough / Good / Very good |
| open / closed / flagged / discarded / broken | Measuring / Done / Unusual / Ignored / Interrupted |
| fence | "higher / lower than usual for a <model>" |

Bike care says "Drive chain lube": "drive chain" is allowed, "chain" alone
is not (`expectPlainWords` checks both).

## App decisions (Phase 2, as changed by Phase 4)

- The odometer is pre-filled with the last reading. Left unchanged, it is
  saved as "not read"; a checkpoint must have a changed reading.
- A missed refuel goes inside the chosen measurement (default: the one that
  started on or before its date), after its entries on or before that date,
  never after the closing checkpoint.
- Km left ("Range left", approximate): fuel at the checkpoint (bars × tank ÷
  bars, or the full tank) + litres counted since − distance ÷ km/L, at the
  current estimate (or the middle of the fence before there is one), as of
  the latest odometer reading. Shown on Home only while measuring.
- Export/import: JSON via Android's own Save as / Open dialogs (Kotlin
  MethodChannel `merabike/android`), in Settings → Advanced. Import replaces
  all data after confirmation and keeps entry ids so decisions still apply.

## Phase 3 decisions (as changed by Phase 4)

- Fuel grade per refuel: Regular / Premium / E10-ethanol-free, or "Not sure"
  (null, never guessed). New refuels default to the last grade used (Regular
  before any). Comparisons use only accepted measurements since the last
  service whose counted fills are all one grade; mixed and untagged ones are
  counted as left out. A difference is claimed only when the ranges don't
  overlap.
- ₹/km = last price paid ÷ the current km/L range: shown as a range. Spend
  counts every refuel (measured or not): last 30 days inclusive and per month.
- Trend: every measurement with a result, its range as a bar, the current
  range as a wash, services as dividers. Charts follow the dataviz skill:
  reference palette (series blue #2a78d6 / #3987e5), unusual = status
  "serious" #ec835a drawn hollow and labelled, ignored = grey, validated
  against the card surfaces #eff5f2 / #171d1b; every chart has a values list.
- Reminders are shown in the app only (no notifications package). Service:
  every N km (rollover-corrected) and/or N days from the last logged service;
  due soon within 300 km / 7 days. Insurance and PUC: due soon within 15
  days. Home shows only due-soon and overdue ones; a service interval with
  no service logged yet gets a hint in the Reminders screen, not on Home.
- Share card: rendered to PNG and shared through the Android share sheet
  via `androidx.core`'s FileProvider, which the Flutter embedding already
  brings: no new dependency. It shares the range, litres and ₹/km only.
- "Log refuel" static app shortcut (Android 7.1+), handled on launch and
  while running.
- Database schema 2 adds `log_entries.fuel_grade`; the 1→2 migration is tested
  on a real schema-1 database.
- Removed in Phase 4: the folder auto-backup (replaced by the account) and
  the first-launch seed (the owner's five entries are now a test fixture,
  `test/support/fixtures.dart`).

## Phase 4 decisions (pending the owner's review)

- First run: Welcome → phone sign-in, skippable, and hidden when the build
  has no cloud → "Your bike". That screen asks three things: the model (or
  "My bike isn't listed": a name and a wide 25–90 km/L fence), the gauge
  bars, and "When do you usually refuel?" (1 bar, 2 bars when the gauge has
  4+, or a full tank). The tank size is asked only for unlisted bikes;
  listed ones use the catalog value, editable in Settings. The first run is
  done once a bike exists.
- Checkpoints: the rider's level is the `checkpointLevel` setting
  (`AnchorLevel.key`: `bars:N` or `full`; default 1 bar). A refuel is an
  anchor exactly when its gauge reading matches that level (`isCheckpoint`);
  there is no anchor toggle. Changing the habit in Settings means the next
  checkpoint interrupts the measurement in progress (engine rule unchanged).
- Log refuel: amount chips first, then gauge chips with a "Checkpoint: …"
  note. The odometer is required only for checkpoints; otherwise it is an
  optional "Add odometer reading". Price, fuel type and date are folded under
  one line, expanded while no price is known yet. A price is required.
- After saving: a measurement starting or a plain refuel gets a short
  snackbar (newest replaces older). A new result in range opens the reveal
  screen: the number counts up, then the range, accuracy, ₹/km, a comparison
  with the previous result ("about the same" under 0.5 km/L) and Share. An
  unusual result gets a snackbar pointing to Home instead.
- Home: one main card (first steps, measuring ring, or the result), plus a
  short line only when it matters: an unusual measurement, a sync conflict,
  the sign-in nudge (only once there are refuels; dismissible), due
  reminders, range left. No red banners.
- Tabs: Home, History, Insights, Settings (account, my bike and checkpoint
  habit, reminders, how it works, Advanced: gauge precision U, odometer
  digits, backup file). Phase 5 replaced the Settings tab with Garage;
  Settings opens from a gear on Home and Garage.
- Account: Firebase Auth phone sign-in (SMS code, no password). One
  Firestore document per rider, `users/{uid}`: `backup` (compact backup
  JSON), `refuels`, `format`, `savedAt`. Rules: `firebase/firestore.rules`
  (riders reach only their own document). Screens use the `CloudAccount`
  interface; without `android/app/google-services.json` Firebase fails to
  start and the app runs on `NoCloud` (sign-in hidden).
- Sync runs once per signed-in number, including at launch for a kept
  sign-in. No copy in the account → upload. Empty phone → restore. Same data
  → nothing. Both differ → the rider chooses "Keep this phone's" or "Use my
  account's". Nothing is uploaded until phone and account are known to match
  (also after a failed sync; Settings offers "Try again"). After that every
  change is saved locally first, then the whole backup is uploaded. Signing
  out keeps the data on the phone.
- Known limit: two phones signed in to one account at the same time
  overwrite each other's copy (the last change wins).
- Cost: phone sign-in needs Firebase's Blaze (pay-as-you-go) plan. The first
  10 SMS a day are free, then about $0.07 per SMS to India (checked Nov 2026;
  confirm on Firebase's pricing page). Test phone numbers are free.

## Phase 5 decisions (pending the owner's review)

- Design: "the instrument cluster" (`docs/design-direction.md`).
  - A graphite hero panel in both themes; one lime accent (#C8F03C, text
    on it #11140A); racing green (#3B6A0F) for accent text in light mode.
  - Figures and headings in Barlow Semi Condensed (OFL, bundled in
    `assets/fonts/`); ₹ in Roboto.
  - Tokens live in `lib/ui/theme/`. Component text styles derive from the
    theme's typography; never set a bare `TextStyle` on a button or chip.
- Charts keep the reference blue (#2A78D6 / #3987E5). Unusual results use
  status coral #F18A59, always hollow and labelled. Lime is never a data
  colour.
- Motion goes through `Motion.of` / `Motion.enabled` (`lib/ui/theme/`);
  with Android's "Remove animations" everything shows at once.
- Theme: Phone / Light / Dark in Settings → Appearance (`themeMode`
  setting; unset means the phone's).
- The headline is the RANGE until the accuracy is Very good (see "Phase 5
  review changes"); the owner rejected leading with one number.
- Garage tab: bike card (nickname, registration, owned since: settings),
  bike care, papers and service, lifetime record, milestones.
- Bike care (`lib/engine/care.dart`): engine oil, drive chain lube, air
  filter, brakes, tyre pressure, battery.
  - Each has a km and/or day interval, editable or off. A listed bike
    starts from its maker's schedule (`care` in `assets/bikes.json`, see
    "Phase 5 review changes"); items the maker leaves out, and unlisted
    bikes, use typical commuter-bike starting points: oil 3,000 km /
    180 days, chain 600 km / 30 days, air filter 6,000 km / 365 days,
    brakes 3,000 km / 90 days, tyres 14 days, battery 180 days.
  - Only intervals the rider changed are stored (`careIntervals`), relative
    to where their bike starts.
  - Due soon in the last 15% of an interval.
  - Care records never end a measurement; only a logged service does.
  - A new service can tick off care done at the same visit.
  - No diagnosis, no guessing of wear.
- Milestones (`lib/engine/milestones.dart`): 10, earned only from entries.
  Each is celebrated once (`milestonesSeen`); ones already earned before
  Phase 5 count as seen.
- Discoveries (`lib/engine/discoveries.dart`): one fact from the log per
  day on Home, never estimated.
- Monthly report: offered on Home on days 1–10 for last month, until closed
  (`reportSeen`).
- What-if in Insights: the rider's own best result since the last service,
  only when its range is wholly above the current range; "at least ₹X
  less" (the +2 km/L what-if was dropped: the owner asked "why 2?").
- Quick amounts on Log refuel: the rider's most-used amounts first, then
  ₹100/200/300/500, four in all.
- Share: a bottom sheet with the graphite card, "Share on WhatsApp"
  (`com.whatsapp`, falling back to the share sheet) and "Share".
- Home-screen widget (`MileageWidget.kt`): the range (or one number at Very
  good) tinted by accuracy, or "Measuring…", plus Log refuel. The app
  pushes a summary when it changes (`AndroidBridge.updateWidget`); no
  periodic updates.
- Schema 3 adds `care_records` (2→3 migration tested). Backup format
  version 2 adds care; version 1 files still load.
- Sync compares data without the screen-state settings (milestonesSeen,
  reportSeen, signInNudgeDismissed, themeMode, phoneReminders,
  notificationsAsked).
- Not built: several bikes, same-bike benchmark, bike photo (each needs the
  owner's go-ahead or a backend); the mileage-drop checklist and per-pump
  comparison (owner said wait).

## Phase 5 review changes (9 Dec 2026, v3; pending the owner's review)

- Range first. Owner: "keep it in range rather than giving a wrong exact
  figure… if we have enough data to confidently give a single figure we'll
  give it, if not we'll ask the rider for more entries".
  - One number only at Very good accuracy (more than 8 L measured,
    `isSingleFigure` in `format.dart`); below that the range is the
    headline, and "Keep logging: about X L more fuel to a checkpoint gives
    one exact number". At 8 L the range is still about ±9%; the owner kept
    the 8 L threshold ("not much strict, it should work properly first").
  - Applies everywhere a mileage is shown: Home, the reveal, History,
    Garage, Insights, the monthly report, discoveries, charts' "Now", the
    share card and the widget (`mileageFigure`, `chainMileage`,
    `estimateMileage`).
  - The reveal compares with last time only when the ranges don't overlap
    ("Clearly higher/lower"), else "In the same range as last time".
- Accuracy colours, on graphite only: Rough amber #F7A440, Good mint
  #62C29A, Very good lime (validated: CVD ΔE 10.2, normal 19.9). On light
  surfaces no three-colour set passed, so text stays ink there and the
  meter's filled segments carry the level. `AccuracyScale` (instruments)
  shows the three zones and where the rider is.
- Bike care per model: `bikes.json` `care` (km/days per item), with
  `careSource` and `careFromManual`. Read from the makers' own documents
  (Dec 2026): Hero Splendor+, HF Deluxe and Glamour maintenance schedules;
  Bajaj Platina 100 and TVS Radeon / StaR City+ 2026 owner's manuals.
  Honda Shine 125 / SP 125 come from published summaries (the manual
  couldn't be downloaded): `careFromManual: false`, flagged to riders
  (owner: okay). Each care screen offers "<Maker>'s schedule" (the
  default) and "What many riders do" (`commonCarePractice`: oil 3,000 km,
  chain 500 km / 30 days, tyres weekly) as one-tap choices. The owner
  wasn't sure which should be the default; the maker's stays.
- Phone notifications (`flutter_local_notifications`, `lib/data/
  phone_notifier.dart`, planner `lib/engine/notices.dart`):
  - Insurance and PUC 15 days before and on the day; a service with a day
    interval 7 days before and on the day; care with a day interval on the
    due day; the monthly report on the 1st at 10:00 after a month with
    refuels. Others at 09:00 local (owner: fine for now). Km-only items
    can't be scheduled
    (no GPS): the app shows them when a reading is logged.
  - Inexact alarms (no exact-alarm permission). HomeShell reschedules all
    when the plan changes; the plugin's boot receiver keeps them.
  - On by default; Settings → "Remind me on my phone" (`phoneReminders`).
    Android 13+ permission is asked once, right after the rider saves a
    reminder or care (`notificationsAsked`), or when the switch is turned
    on; never at launch.
  - Needs compileSdk 37 and core library desugaring (app build.gradle).
- What-if: see Phase 5 decisions.
- Branding: adaptive launcher icon (gauge mark on graphite, monochrome
  layer for themed icons) + legacy PNGs for Android 7; splash with the
  mark and the "MeraBiKE" wordmark (Android 12+ styles in `values-v31`,
  `values-night-v31`; older ones via `launch_background.xml`); notification
  icon `ic_stat_merabike` (kept from shrinking by `res/raw/keep.xml`);
  `BrandMark` (bike_art.dart) on Welcome and the share card.
- App tour (`lib/ui/tour_screen.dart`, owner's request): four swipeable
  pages after "Your bike" (log every refuel; your checkpoint, with the
  odometer needed only there; checkpoint to checkpoint; a range first,
  then one number), each naming the rider's own checkpoint level. Skip on
  every page but the last; Back also ends it. Shown once, only to a rider
  with no refuels (`tourSeen`, screen-state); Settings → "Take the tour"
  replays it.
- Log refuel never says a bare "optional" for the odometer: away from a
  checkpoint it says "Needed only at your checkpoint (1 bar): the km
  between two checkpoints is what counts." (The owner asked why the
  odometer was optional.)

## Layout

- `lib/engine/`: models (inputs), chain (outputs; `AnchorLevel.key/parse`),
  analysis (`analyzeLog`, rollover, warnings), estimate, logging_rules
  (checkpoints, anchor effect, missed-refuel placement, km left), insights
  (₹/km, spend, grade comparison, trend, average price, what-if, month
  report, best-result what-if), reminders, care (bike care intervals,
  status, `careDefaults`, `commonCarePractice`), notices (which reminders
  become phone notifications), milestones, discoveries (+ quick amounts),
  bike_catalog (+ each model's care schedule)
- `lib/data/`: Drift database (`database.dart` + generated `.g.dart`),
  repository (+ `SettingKeys`), JSON backup codec, `cloud_account.dart`
  (interface, `NoCloud`), `firebase_account.dart`, `android_bridge.dart`,
  `phone_notifier.dart` (`PhoneNotifier`, `LocalNotifier`, `NoNotifier`)
- `lib/app/app_state.dart`: `AppState` (ChangeNotifier: data, analysis,
  refuel outcomes, account sync) + `AppScope` (`of` rebuilds, `read` for
  callbacks)
- `lib/ui/`: first_run (welcome), tour_screen, sign_in_screen, bike_form,
  home_screen,
  refuel_form_screen, celebration_screen (the reveal), missed_refuel_screen,
  history_screen, insights_screen, garage_screen, care_screen,
  month_report_screen, service_form_screen, settings_screen, how_it_works,
  charts, share_card, form_fields, format (plain words)
  - `lib/ui/theme/`: tokens (palette, radii, motion) and app_theme
    (`buildTheme`, `figureStyle`, `Brand`)
  - components (cluster panel, cards, pills, rows, lime button, count-up),
    instruments (accuracy meter, `AccuracyScale`, `MileageHeadline`, ring,
    gauge picker, `CheckpointGauge`), bike_art (drawn bike, `BrandMark`)
- `android/.../MainActivity.kt`: channel `merabike/android`: Save as / Open,
  share sheet (optionally to one app), shortcut, widget update.
  `MileageWidget.kt` + `res/layout/mileage_widget.xml` +
  `res/xml/mileage_widget_info.xml`. `res/xml/shortcuts.xml`,
  `res/xml/file_paths.xml`. Icon: `mipmap-anydpi-v26/ic_launcher.xml`,
  `drawable/ic_launcher_foreground.xml` (also the splash icon),
  `ic_launcher_monochrome.xml`, `ic_stat_merabike.xml`; legacy PNGs and
  `drawable-*/splash_wordmark.png` come from `tool/brand/render_icons.py`
  (Python + Pillow): edit the vector, then re-render the PNGs to match.
  The google-services Gradle plugin is applied only when
  `android/app/google-services.json` exists.
- `firebase/firestore.rules`: paste into the Firebase console.
- `assets/bikes.json`: UNVERIFIED placeholder specs and km/L fences; each
  model's maker care schedule with its source
- `assets/fonts/`: Barlow Semi Condensed 500/600/700 + `OFL.txt`
  (registered with `LicenseRegistry` in `main.dart`)
- `tool/screenshots/screens_test.dart`: renders 31 screens with real fonts
  to `build/screenshots/after/` (`--update-goldens`); not part of
  `flutter test`.
- `test/support/`: fake_bridge, fake_cloud, fake_notifier, fixtures (the
  owner's five refuels), backup_fixture. `test/ui/harness.dart`: the app over an
  in-memory database, plus `expectPlainWords` and `expectAllLabelled`.
- `test/engine/`, `test/data/`, `test/ui/`
- `docs/competitor-analysis.md`: competitor research (Nov 2026) with a
  prioritised feature list. Read it before proposing new features.

## Commands

- `flutter test`: all tests. `flutter analyze`: lints.
- `dart run build_runner build`: regenerate Drift code after editing tables.
- The owner views the app by copying APKs to the phone. No USB debugging:
  the phone is old, and the owner won't take the risk, so never suggest
  `flutter run`/`install` or adb. They build release APKs themselves into
  `releases/` (not in git), versioned `MeraBiKE-v1.apk`, `-v2`, ….
  - v1 is the arm64 APK (versionCode 2001).
  - The phone needs Android 7.0+ (minSdk 24) and a 64-bit APK.
  - Release builds are signed with this laptop's debug key (the template
    default), so they match the Firebase fingerprints below and install
    over each other.
- A quick local check: `flutter build apk --debug --target-platform android-arm64`.
- Toolchain: Flutter `D:\dev\flutter`, JDK 17 `D:\dev\jdk-17`, Android SDK
  `D:\dev\android-sdk` (set via `flutter config`). NDK 28.2, build-tools 36.1.
- If a build fails within seconds on "Could not GET ... storage.googleapis.com"
  (Flutter engine jars), the Gradle daemon survived a network drop in a bad
  state: run `android\gradlew.bat --stop` (with `JAVA_HOME=D:\dev\jdk-17`) and
  build again. The debug engine jars are ~110–180 MB each, so the first build
  per ABI is slow on this connection.
- `android/gradle.properties` keeps two Kotlin settings; leave both:
  - `kotlin.incremental=false`: the pub cache (plugin sources) is on C: and
    the project on D:, and Kotlin's incremental caches can't span drives
    ("Could not close incremental caches").
  - `kotlin.compiler.execution.strategy=in-process`: no separate Kotlin
    daemon, which matters on this 7 GB laptop.
- Debug signing fingerprints for Firebase (SHA-1 and SHA-256):
  `D:\dev\jdk-17\bin\keytool -list -v -keystore %USERPROFILE%\.android\debug.keystore -alias androiddebugkey -storepass android -keypass android`
