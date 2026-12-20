# MeraBiKE

Android app (Flutter) that estimates a motorcycle's real fuel mileage from
partial refuels, without full-tank tests. Started as the owner's personal
app; since Phase 4 it is built as a product for any rider in India. Works
fully offline. Optional sign-in (phone number + SMS code) keeps a cloud copy
of the rider's data. No GPS, no ads. Sharing mileage (for bike rankings),
app usage stats and collecting the rider's logs (v4.1.4) happen only with
the rider's yes (Dec 2026).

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
  `flutter_timezone` (notifications, approved Dec 2026),
  `firebase_analytics` (usage stats, approved Dec 2026), plus the standard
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

## Measuring rule (the core of the product; change only with the owner)

Rule v2, the owner's, Dec 2026 (v4.1.1). It replaced "anchor to anchor at
the same level".

- Mileage = distance ÷ fuel burned.
- ANCHOR: any refuel with an odometer reading AND a gauge reading (bars, Full
  or Ran out). Levels need not match. `RefuelEntry.isAnchor` is derived.
- A CHAIN runs from one anchor to the next.
  - Distance = end odometer − start odometer.
  - Fuel burned = litres added + (start level − end level).
  - Litres added = the counted fills, each amount ₹ ÷ price ₹/L.
- Refuels without both readings need only amount and date.
- Gauge read BEFORE filling (bars, Ran out): the start's fill is counted;
  the end's fill is not (it starts the next chain).
- Full (filled to the neck, read AFTER filling): the start's fill is not
  counted; the end's fill is.
- Level of one reading (`TankReading.of`, `lib/engine/gauge.dart`). Bar size
  = tank ÷ gaugeBars: bars are assumed evenly spaced. U is the error of that
  one reading.

  | Reading | Level | U |
  |---|---|---|
  | Just dropped to N ≥ 1 bars | N × bar | 0.5 L (per bike, Advanced) |
  | Just dropped to 0 bars (last bar just went) | bar ÷ 2 | 0.5 L |
  | Any other N ≥ 1 bars | (N − 0.5) × bar | bar ÷ 2 |
  | Any other 0 bars | bar ÷ 4 | bar ÷ 4 |
  | Full | tank | 0.15 L |
  | Ran out (engine stopped) | 0 | 0.2 L |

  "Just dropped" (`justDropped`) is ticked for the rider when the reading
  equals their usual level, and they can untick it.
- Real gauges are often NOT linear (a long reserve bar). The TVS manuals
  prove it (Radeon: 1 bar shows at about 3 L of 10 L, where even bars say
  2 L). A habit chain (same level both ends) is unaffected: its levels
  cancel.
- Maker's levels (idea F, v4.1.2; the owner moved it up after the TVS
  finding): `bikes.json` `gaugeLevels` = litres when the gauge drops to
  0, 1, … bars, from the maker's manual (gaps spaced evenly, noted in
  `gaugeSource`). They replace the even-bar table for bars readings:
  just dropped to N = drop(N) ± prefill U; any other time = the middle of
  drop(N − 1)…drop(N) ± half that span (0…drop(0) for 0 bars; drop(all
  bars) = tank). Full and Ran out are unchanged. Applied by
  `withCatalogModel` while the rider keeps the listed tank size and bar
  count; not stored with the bike. So far: TVS Radeon (digital), StaR
  City+ and Raider 125. Later: learning them from full-to-full
  measurements (idea D).
- Chain U = √(start U² + end U²). Band: low = d ÷ (L + U), estimate = d ÷ L,
  high = d ÷ (L − U); high is null (unbounded) when L ≤ U.
- Accuracy from the band's half-width ÷ estimate (`relativeSpread`):
  Very good ≤ 10%, Good ≤ 20%, else Rough (`Confidence.forSpread`).
  One number only at Very good.
- Unusual only when the WHOLE band lies outside the expected km/L range:
  the bike model's (`FlagBasis.bikeModel`) until the rider's own mileage
  since the last service is Very good; from then on their own range
  widened by 10% each side (`ownMileageMargin`, `FlagBasis.ownMileage`),
  which REPLACES the model's (v4.1.2: a bike that really is thirstier than
  its model, like the owner's 32 km/L Glamour, is questioned once, not on
  every measurement). The 10% and the replacing are Claude's judgement
  calls; pending the owner's review. Prompts depend on direction:
  - too high → "Missed a refuel?" (add amounts)
  - too low → "Logged a fill twice or a wrong amount?" (edit/delete entries)
  - both also offer "My bike may need attention" (accept) and "Ignore it"
    (discard).
- A SERVICE entry (date + odometer + note) ends any open chain without a
  result. Pre-service and post-service results are never averaged together.
- Overall estimate = Σdistance ÷ Σburned of accepted chains since the last
  service.
- Odometer rollover: a drop of more than 90% of the odometer's maximum
  (from its digit count, default 5) is a rollover, not an error.

## Engine decisions (Phase 1 review, as changed by rule v2)

- `analyzeLog(log, bike, decisions:)` reads the log in list order; storage
  owns the ordering. Dates and odometers are only checked for mistakes.
- A gauge reading without an odometer is informational only. At most one of
  bars / Full / Ran out; `justDropped` needs bars.
- One chain at a time: every anchor closes the open chain and starts the
  next.
- Statuses: open; closed (counts, including unusual chains the user
  accepted); flagged; discarded; broken (ended with no result: service,
  odometer not increasing, or no fuel burned).
- Accept/discard decisions are keyed by (start anchor id, end anchor id) and
  ignored once the chain's anchors change. The latest decision wins.
- Overall band: back-to-back accepted chains share readings, so their inner
  reading errors cancel; each unbroken run keeps √(first start U² + last
  end U²). Separate runs combine as √ΣU². Overall accuracy from its spread.
- Warnings, not errors: odometer or date going backwards, a reading with more
  digits than the odometer, gauge bars above the bike's count, a fill larger
  than the tank. A rollover is reported as information.

## Words riders see (Phase 4)

The engine keeps its precise terms; the UI (`lib/ui/format.dart`) maps them:

| Engine | Rider sees |
|---|---|
| anchor | not named (v4.1.1): "a refuel with the odometer and gauge" |
| chain | measurement |
| band | range, e.g. "40.6–54.9 km/L" |
| confidence Low / Medium / High | accuracy Rough / Good / Very good |
| U, spread, litres, ÷ | never shown: no maths on screen (owner, Dec 2026) |
| open / closed / flagged / discarded / broken | Measuring / Done / Unusual / Ignored / Interrupted |
| fence | "higher / lower than usual for a <model>" |

Bike care says "Drive chain lube": "drive chain" is allowed, "chain" alone
is not (`expectPlainWords` checks both).

## App decisions (Phase 2, as changed by Phase 4)

- The odometer field is always shown and always optional (v4.1.1). It is
  pre-filled with the last reading; left unchanged on a new refuel, it is
  saved as "not read".
- A missed refuel goes inside the chosen measurement (default: the one that
  started on or before its date), after its entries on or before that date,
  never after the closing refuel.
- Km left ("Range left", approximate): the level at the chain's start
  reading + litres added since − distance ÷ km/L, at the
  current estimate (or the middle of the fence before there is one), as of
  the latest odometer reading. Shown on Home only while measuring (since
  v4.1.4 as a tile, not the one line).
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
- The rider's usual level is the `checkpointLevel` setting
  (`AnchorLevel.key`: `bars:N` or `full`; default 1 bar; 0 bars, "When the
  last bar goes", added in v4.1.1). Since rule v2 it only pre-ticks "just
  dropped" (`isUsualLevel`) and names the tip "refuelling just as it drops
  to … gives the sharpest number".
- Log refuel: amount chips first, then gauge chips (bars, Filled to full,
  Ran out, Didn't look) with a "Just dropped to N bars" tick, then the
  odometer. With both readings a note says the refuel starts or completes a
  measurement. Price, fuel type and date are folded under one line,
  expanded while no price is known yet. A price is required. Since v4.1.2
  the fold also has an optional "Litres from the pump" (idea E,
  `RefuelEntry.pumpLitres`): when typed, the refuel's litres are the
  pump's, and the price is filled in as amount ÷ litres.
- After saving: a measurement starting or a plain refuel gets a short
  snackbar (newest replaces older). A new result in range opens the reveal
  screen: the number counts up, then the range, accuracy, ₹/km, a comparison
  with the previous result ("about the same" under 0.5 km/L) and Share. An
  unusual result gets a snackbar pointing to Home instead.
- Home: one main card (first steps, measuring ring, or the result), plus
  AT MOST ONE line (v4.1.2; owner: Home repeated Insights and showed the
  monthly spend twice). Priority: sync conflict; papers due (insurance,
  PUC, service; several = "N things due"); a new milestone; last month's
  report; an unusual measurement; the sharing offer; the sign-in nudge;
  bike care due; the next-step tip; range left; the day's discovery (not
  this month's spend). Short-lived, one-tap items go before what stays
  until the rider acts, so nothing is hidden for good. Since v4.1.4 four
  tiles follow (this month's spend, the petrol price, the odometer, range
  left), and "Tip: add today's odometer" sits where range left was; ₹/km
  stays in Insights, the bike in Garage (its card no longer repeats the
  mileage). No red banners.
- Next-step tip (idea C, `nextStepFor`): "Tip: fill to the top next time"
  only while a Full reading would lift the measurement in progress a whole
  accuracy step above the rider's usual level. Never for riders who fill
  to the top.
- Tabs: Home, History, Insights, Settings (account, my bike and refuel
  habit, reminders, Advanced: gauge precision U, odometer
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
- Schema 5 (v4.1.2) adds `log_entries.pump_litres`; backup format 4 adds
  `pumpLitres` (written only when typed); version 3 files still load.
- Schema 4 (v4.1.1) adds `log_entries.ran_out` and `just_dropped`; the 3→4
  migration marks old anchors with bars as just dropped (they were read at
  the moment a bar went). `is_anchor` is still written, derived, for older
  readers. Backup format 3 adds ranOut and justDropped; versions 1 and 2
  still load.
- Schema 3 adds `care_records` (2→3 migration tested). Backup format
  version 2 adds care; version 1 files still load.
- Sync compares data without the screen-state settings (milestonesSeen,
  reportSeen, signInNudgeDismissed, themeMode, phoneReminders,
  notificationsAsked, tourSeen, pointersSeen, and the sharing choices:
  shareResults, shareUsage, riderName, sharingAsked, shareLogs).
- Not built: several bikes, same-bike benchmark, bike photo (each needs the
  owner's go-ahead or a backend); the mileage-drop checklist and per-pump
  comparison (owner said wait).

## Phase 5 review changes (9 Dec 2026, v3; pending the owner's review)

- Range first. Owner: "keep it in range rather than giving a wrong exact
  figure… if we have enough data to confidently give a single figure we'll
  give it, if not we'll ask the rider for more entries".
  - One number only at Very good accuracy (since v4.1.1: range within
    ±10%, `isSingleFigure` in `format.dart`); below that the range is the
    headline, and "Keep logging: a few more refuels give one exact number".
    (v3 used more than 8 L measured.)
  - Applies everywhere a mileage is shown: Home, the reveal, History,
    Garage, Insights, the monthly report, discoveries, charts' "Now", the
    share card and the widget (`mileageFigure`, `chainMileage`,
    `estimateMileage`).
  - The reveal compares with last time only when the ranges don't overlap
    ("Clearly higher/lower"), else "In the same range as last time".
  - Since v4.1.1 the reveal's headline is the mileage since the last
    service ("Your mileage now"), with this measurement's range below it.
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
  pages after "Your bike" (log every refuel; the gauge and the odometer,
  whenever you can; refuel at any level, with the rider's usual level as
  the sharpest; a range first, then one number; since v4.1.1, no maths).
  Skip on every page but the last; Back also ends it. Shown once, only to a rider
  with no refuels (`tourSeen`, screen-state); Settings → "Take the tour"
  replays it.
- Log refuel never says a bare "optional" for the odometer. Since v4.1.4
  it says "Your mileage needs the odometer now and at a later refuel." (or,
  pre-filled, "Shows your last reading: change it to today's. Your mileage
  needs it."); editing says "Add it whenever you can."

## Every commuter bike (10 Dec 2026, v4.1.3; pending the owner's review)

The owner: "7 bars" (their Glamour) and "go ahead" with all commuter bikes
(motorcycles first), each with its own picture at Home's top left; then
"make sure that the bike 2d images look very realistic with colors, shape
and everything".

- `assets/bikes.json` lists 27 models: Hero, Honda, Bajaj, TVS and Yamaha
  commuters.
  - Bar counts read from a manual picture or the owner say so in
    `gaugeSource`; the rest are marked as guesses there (riders confirm
    their count at setup).
  - The Glamour has 7 bars.
  - Models whose maker schedule wasn't read have no `care`; they use the
    typical intervals and say "A starting point…".
- `withCatalogModel` (at load) gives a stored listed bike the catalog's
  current expected range and gauge levels. Before v4.1.3 a bike kept the
  range from its setup day. An unlisted bike keeps its own.
- Pictures: since v4.1.5 the owner's two photos (see "The owner's bike
  pictures"). v4.1.3's pictures drawn in code from a per-model `look`
  are gone (they are in git history, commit ca0bac7).
  - They show at Home's top left (beside the name), in Garage, in the bike
    picker and under "Your bike"; `BikeBadge` puts one on a graphite tile
    for light pages.
- The bike picker (`bike_picker_screen.dart`) is a full screen with a
  search box, the bikes grouped by maker with their pictures, and "My
  bike isn't listed" on top. It replaced the dropdown.
- The rider's own colour (Garage → bike details → Colour, `bikePaint`)
  was removed in v4.1.5: a photo can't be recoloured. A stored
  `bikePaint` is left alone and no longer read.

## The owner's v4.1.3 feedback (19 Dec 2026, v4.1.4; pending the owner's review)

Details: `docs/phase5-changelog.md`. The bike picture followed in v4.1.5
(see "The owner's bike pictures").

- Odometer at the start and the end: Log refuel's helper says so, and a
  first refuel saved without odometer and gauge (no measurement open)
  asks once: "Add them" or "Save without". The tour's page 2 says so.
- Odometer reading any time (`RefuelFormScreen(reading: true)`, "Update
  odometer"): amount 0, no pump litres (`RefuelEntry.isReading`). With a
  gauge it is an anchor that adds no fuel, so the rule is unchanged.
  Readings never count as refuels: use `log.fills` (models.dart), not
  `whereType<RefuelEntry>()`, for counts, spend, prices, milestones and
  discoveries; `analyzeLog` still sees them.
- "How MeraBiKE works" removed (`how_it_works.dart` deleted).
- Home tiles (`home_tiles.dart`): this month's spend (owner OK'd money on
  Home), Petrol (own price, else the city's "as of" date; tap to type
  one: `savePrice`), Odometer (Update), Range left while measuring, else
  Last refuel. "Tip: add today's odometer" when measuring and the last
  reading is 3+ days old.
- City prices: setup's "About you" asks the name and the city (14 cities
  or "Another city"; settings `riderName`, `city`). A new refuel starts at
  the last price paid, else the city's (`startingPrice`).
- History: Log refuel and Log a service on top (no FAB there), the
  feeding bike (`FeedStrip`), the log in its own 460-high scroll box, a
  chart of the last 8 refuels.
- Insights: spend drills month → weeks (1–7, 8–14, 15–21, 22–28, 29–end;
  `weeklySpend`) → days (`dailySpend`).
- Milestones: "Celebrate" on Home's line, or an earned badge in Garage,
  opens the confetti blast (`confetti.dart`, custom painter); its "Nice"
  marks them seen.
- Loading screen at every launch: 1.5 s, tap to skip, the rider's bike
  and one random tip (`loadingTips`). `MeraBikeApp(loading: false)` in
  tests.
- Pointers (`coach_marks.dart`) after the tour, or once for riders who
  had it: Log refuel, Odometer, Garage; Skip ends them (`pointersSeen`).
  The test harness starts with them seen unless `AppHarness(pointers:
  true)`.
- Collected logs (owner: "please grant permission to track your logs for
  better improvements"): asked once at setup, only in cloud builds:
  "Please allow MeraBiKE to collect your logs", Allow / Not now
  (`shareLogs`). Allow also turns on usage stats. Firestore
  `riderLogs/{uid}`: name, city, model, listed, appVersion, refuels,
  kmpl/low/high, and `log` (compact backup JSON with only checkpointLevel,
  careIntervals, city and bikeEngine from settings: never the number plate,
  phone number or a location). Replaced on every change; off deletes it.
  Switch: Sharing and privacy → "Help improve MeraBiKE".
- Feedback: Settings → Send feedback (cloud builds only), Firestore
  `feedback` (text ≤ 2000, name, model, appVersion, uid).
- The owner must set up Firebase and add `google-services.json` for the
  logs, feedback, sign-in and rankings to work (`docs/firebase-setup.md`).

## The owner's bike pictures (19 Dec 2026, v4.1.5; pending the owner's review)

The owner sent two images ("take these images"): one for bikes below
150 cc, one for 150 cc and above. They replace the drawn pictures.

- Files: `assets/bikes/below150.webp` (a black commuter with red graphics,
  three-quarter view) and `from150.webp` (a black retro roadster with a
  cream tank panel, side view).
  - Their backgrounds were already transparent. They are trimmed to the
    bike and scaled to the same height and ground line on a 3:2 canvas
    (1050×700, WebP, about 135 KB each).
  - Checked for logos, badges and text (tank, engine, exhaust,
    headlamps): none. The name stays as text.
- Which picture: `EngineSize.ofCc` (bike_catalog.dart), 150 cc and up is
  `from150`.
  - Each listed model has `cc` in bikes.json: displacement as the makers
    publish it, filled in from Claude's knowledge, not re-read online.
    Only the picture depends on it. Only the Honda Unicorn and SP 160
    (162.71 cc) are 150 or more.
  - The Pulsar 150 (149.5 cc) and FZ-S Fi (149 cc) get the commuter
    picture. Raise this with the owner.
  - An unlisted bike: "Your bike" (and Settings → my bike, the same
    form) asks "Engine size": Below 150 cc / 150 cc or more. It is the
    `bikeEngine` setting (`EngineSize.name`; unset counts as below), bike
    data, so it syncs; it is cleared when a listed model is picked.
    `AppState.engineSize` gives the bike's.
- The bikes are black, so on graphite `BikeArt` lays a soft oval of light
  behind them (`_Spotlight`, fading out inside the frame).
- History's strip: the bike parks further left and the litres float up
  on its right, where the drop was (the photo fills the strip's height).
- The loading screen decodes both pictures while it shows.
- Removed: the drawn pictures (`BikeLook`, `look` in bikes.json,
  `tool/screenshots/bike_art_test.dart`) and the colour choice.

## Sharing and rankings (9 Dec 2026, v4.1; pending the owner's review)

The owner asked to collect rider data "for analytics, leaderboard and other
uses", chose: mileage results AND app usage stats, with rider names "so we
can announce them on leaderboards"; consent "ask once, off until yes";
leaderboard "bike models ranked, as of now".

- Nothing leaves the phone without the rider's yes. Two separate choices in
  Settings → "Sharing and privacy" (`sharing_screen.dart`), both off at
  first. Offered once on Home after the first result ("How does your bike
  compare?", `sharingAsked`); "Not now" is final there.
  - "Share my mileage": a name is required (shown as possibly announced on
    leaderboards). One Firestore record per rider, `community/{uid}`:
    name, model, listed, current kmpl/low/high/litres, ranks, refuels, and
    up to 30 results (month, kmpl, range, litres, fuel type). Never the
    phone number, location, amounts, readings or dates finer than a month
    (`lib/engine/community.dart`). Replaced on every change that alters it.
  - "Share how I use the app": Google Analytics for Firebase. Collection is
    off in the manifest until then; no advertising id, no ad signals. The
    advertising permissions Firebase brings (AD_ID, ACCESS_ADSERVICES_*,
    the install referrer) are removed in `AndroidManifest.xml`
    (`tools:node="remove"`, v4.1.2).
    Events: tab_opened, refuel_logged, result_shown, care_logged,
    service_logged, reminders_saved, card_shared, rankings_opened,
    app_problem (kind only, never the message). Events can't cover the
    first run (consent comes after the first result).
  - "Delete what I've shared" removes the record and resets analytics.
    Data Google already received can only be deleted from the console.
- Riders who haven't signed in get an anonymous Firebase id to own their
  record. It never starts the account backup (that follows a phone
  number). Signing in by phone links the number to that id, so the record
  stays theirs; signing out takes the record down and shares it again
  under the next id.
- Bike rankings (`rankings_screen.dart`, from Insights): catalog models by
  the average of riders' measured ranges, each rider once, only riders at
  Good accuracy or better (`ranks`), ranked once 10 riders count
  (`rankMinRiders`, raised from 3 in v4.1.2); others listed as waiting.
  Insights offers the rankings only once some model is ranked
  (`rankingsReady`, checked at launch; hidden offline or on an error), so
  no empty or broken screen shows. No rider is named in the
  app; names are for the owner's announcements (read them in the Firebase
  console). One Firestore aggregation query per model.
- Firestore: `firebase/firestore.rules` (riders write only their own
  record, validated; any signed-in app user can read records, for the
  rankings) and `firebase/firestore.indexes.json` (model + ranks).
- Without `google-services.json` all of this is hidden (`NoCommunity`,
  `NoUsageStats`), like sign-in. Setup steps: `docs/firebase-setup.md`.
- Wording: Welcome now says "Works offline. No ads. You choose what to
  share"; Settings shows "Sharing and privacy" (or "Privacy" without a
  cloud).

## Layout

- `lib/engine/`: models (inputs), gauge (`TankReading`: a reading's level
  and U), chain (outputs; `AnchorLevel.key/parse`, `relativeSpread`,
  `Confidence.forSpread`), analysis (`analyzeLog`, rollover, warnings),
  estimate, logging_rules (usual level, anchor effect, missed-refuel
  placement, km left, next-step tip), insights
  (₹/km, spend, grade comparison, trend, average price, what-if, month
  report, best-result what-if), reminders, care (bike care intervals,
  status, `careDefaults`, `commonCarePractice`), notices (which reminders
  become phone notifications), community (shared record, model ranking),
  milestones, discoveries (+ quick amounts), fuel_prices (city price
  list), bike_catalog (+ maker
  gauge levels and the current range, `withCatalogModel`; each model's
  care schedule; its `cc` and `EngineSize`, which picks its picture)
- `lib/data/`: Drift database (`database.dart` + generated `.g.dart`),
  repository (+ `SettingKeys`), JSON backup codec, `cloud_account.dart`
  (interface, `NoCloud`), `firebase_account.dart`, `android_bridge.dart`,
  `phone_notifier.dart` (`PhoneNotifier`, `LocalNotifier`, `NoNotifier`),
  `community.dart` (`CommunityService`, `UsageStats`, No* versions),
  `firebase_community.dart` (Firestore records + rankings, Analytics)
- `lib/app/app_state.dart`: `AppState` (ChangeNotifier: data, analysis,
  refuel outcomes, account sync) + `AppScope` (`of` rebuilds, `read` for
  callbacks); `lib/app/version.dart`: `appVersion` (keep in step with
  pubspec)
- `lib/ui/`: first_run (welcome), tour_screen, sign_in_screen, bike_form,
  bike_picker_screen, home_screen, sharing_screen, rankings_screen,
  refuel_form_screen, celebration_screen (the reveal), missed_refuel_screen,
  history_screen, insights_screen, garage_screen, care_screen,
  month_report_screen, service_form_screen, settings_screen,
  feedback_screen, loading_screen, home_tiles, feed_strip (History's
  bike that eats the fill), confetti (milestone blast), coach_marks
  (pointers), charts, share_card, form_fields, format (plain words)
  - `lib/ui/theme/`: tokens (palette, radii, motion) and app_theme
    (`buildTheme`, `figureStyle`, `Brand`)
  - components (cluster panel, cards, pills, rows, lime button, count-up),
    instruments (accuracy meter, `AccuracyScale`, `MileageHeadline`, ring,
    gauge picker, `CheckpointGauge`), bike_art (`BikeArt`: the owner's
    picture for the bike's `EngineSize`, with a soft light behind it;
    `BikeBadge`; `BrandMark`)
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
- `firebase/firestore.rules`: paste into the Firebase console;
  `firebase/firestore.indexes.json`: the rankings index.
  `docs/firebase-setup.md`: switching the cloud features on.
- `assets/bikes.json`: specs (tanks checked against the makers, Dec 2026;
  `verified` stays false until the owner checks a model), km/L fences
  from claimed mileage (`fenceSource`: 60% of the lowest claim to 115% of
  the highest claim or road test), the makers' gauge levels, each model's
  maker care schedule with its source (where read), and its engine size
  `cc`
- `assets/bikes/`: the owner's two bike pictures, `below150.webp` and
  `from150.webp` (1050×700, transparent; see "The owner's bike
  pictures")
- `assets/fuel_prices.json`: regular petrol ₹/L for 14 cities, with the
  day it was read (`asOf`) and its sources; refresh before a release
- `assets/fonts/`: Barlow Semi Condensed 500/600/700 + `OFL.txt`
  (registered with `LicenseRegistry` in `main.dart`)
- `tool/screenshots/screens_test.dart`: renders 53 screens with real fonts
  to `build/screenshots/after/` (`--update-goldens`); not part of
  `flutter test`. It waits for pictures to decode before each shot.
- `test/support/`: fake_bridge, fake_cloud, fake_notifier, fake_community
  (also FakeUsageStats; `AppHarness(sharing: true)`), fixtures (the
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
  `releases/` (not in git), versioned `MeraBiKE-v1.apk`, `-v2`, … up to
  v4.1; from then on `MeraBiKE-v4.1.1.apk`, `-v4.1.2`, … (owner: "don't
  make them v5, 6, 7"). pubspec `4.1.1+6`, `4.1.2+7`, ….
  - v1 is the arm64 APK (versionCode 2001).
  - Up to v4.1.1 APKs were arm64 only, and would crash on 32-bit phones
    (plugin libraries made Android pick a 32-bit folder with no Flutter
    engine). From v4.1.2: `flutter build apk --release --target-platform
    android-arm,android-arm64` (about 41 MB, 32- and 64-bit ARM); release
    packaging drops other ABIs (`androidComponents` in
    `android/app/build.gradle.kts`). For Play: `flutter build appbundle`.
  - Phones need Android 7.0+ (minSdk 24).
  - Signing: with `android/key.properties` (git-ignored; steps in
    `docs/release-signing.md`) release builds use the release key; without
    it, this laptop's debug key (the template default), which matches the
    Firebase fingerprints below and installs over earlier test APKs. The
    owner hasn't created the release key yet; it must exist before the
    pilot.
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
