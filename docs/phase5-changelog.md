# Phase 5 changelog: "a product people love"

December 2026. Built from the "World-Class Product Transformation" brief.
The research and design reasoning are in `docs/design-direction.md`. The
engine's rules (anchors, chains, ranges, accuracy, the fence, services,
rollover) are unchanged. No packages were added.

Screens before and after: run
`flutter test tool/screenshots/screens_test.dart --update-goldens`; images
go to `build/screenshots/after/` (23 screens, light and dark).

## Look and feel

- **A design system**, "the instrument cluster":
  - `lib/ui/theme/` has the tokens (colour, type, space, radii, motion) and
    the light and dark themes.
  - `lib/ui/components.dart`: cluster panel, card, eyebrow, stat tile,
    status pill, attention row, lime action button, empty state, counting
    number, entrance.
  - `lib/ui/instruments.dart`: accuracy meter, range bar, measuring ring,
    fuel-gauge picker, thin progress.
  - `lib/ui/bike_art.dart`: a drawn commuter bike, no image files.
- **Look:** a graphite hero panel in both themes, with one lime accent
  (racing green for accent text in light mode).
- **Type:** figures and headings use Barlow Semi Condensed (SIL Open Font
  Licence, in `assets/fonts/`, listed under "About and licences"). ₹ is set
  in Roboto, since Barlow has none.
- **Themes:** light, dark, or follow the phone (Settings → Appearance).
- **Motion:** entrances, the counting number and the closing ring. All of it
  switches off with Android's "Remove animations" setting; a test checks the
  reveal shows everything at once then.
- **Launch screen:** graphite instead of white.

## Screens

- **Welcome, Your bike, Sign in:** restyled; same questions and flow.
- **Home:**
  - The main card shows one of three states. Before any refuel: the first
    steps, with a mini gauge. While measuring: a ring of litres logged,
    and an accuracy ladder (Rough → Good from 4 L → Very good from 8 L).
    With a result: the km/L as the headline, then the range, a range bar,
    accuracy, km and litres measured, and progress of the next measurement.
  - Below it, two tiles: this month's spend and fuel cost per km (or the
    last price).
  - Short lines, each shown only when it matters: a new milestone, an
    unusual measurement, a sync conflict, the sign-in nudge, due reminders,
    care due, range left, last month's report.
  - One "From your log" discovery a day.
  - Settings moved behind a gear.
- **Log refuel:**
  - Amount first: a large ₹ field showing the litres it buys, and four
    quick amounts from the rider's own most-used amounts.
  - Then a gauge picker drawn like a fuel gauge (E 0 1 2 … F), with the
    checkpoint level flagged.
  - The checkpoint note and the odometer slide in only for a checkpoint.
  - Price, fuel type and date stay folded into one line.
  - Save is pinned under the thumb.
- **Mileage reveal:**
  - A graphite screen whose ring closes as the number counts up.
  - Then the range, accuracy, and "How it was worked out": km ÷ L = km/L,
    and which checkpoints.
  - Then ₹ per km, the change since last time, any new milestones, and
    Share.
  - It still appears only when the engine closes a measurement in range.
- **History:** measurement cards with a status pill, a big km/L and its
  range; checkpoints flagged.
- **Insights:**
  - Fuel money: spend in the last 30 days and per day, ₹/km as a range,
    and the average price paid (litres-weighted, 90 days).
  - A what-if: "at +2 km/L, the same riding would have cost about ₹X less",
    labelled as one.
  - Spend by month as columns with a values list.
  - The mileage trend, each measurement's range drawn as a soft bar; a
    steadiness note.
  - The fuel comparison.
  - A calm empty state before any refuel.
- **Garage (new tab):**
  - The bike card: name or nickname, number plate, "yours since", the
    drawing, odometer, km/L, tank.
  - Bike care rows with countdowns.
  - Papers and service.
  - "Your record" (lifetime spend and litres) and a milestones grid.
- **Bike care (new):**
  - Engine oil, drive chain lube, air filter, brakes, tyre pressure and
    battery.
  - Each has a status, a "Log it" form (date, odometer, note), a "Remind
    me" interval in km and/or days, which can be changed or switched off,
    and its history.
  - Logging a service can tick off care done at the same visit.
  - Care never ends a measurement; only a logged service does, as before.
- **Monthly report (new):**
  - On days 1–10 of a month, Home offers last month's report until it is
    closed.
  - It shows spend and the change against the month before, refuels,
    litres, average price, km ridden and the month's results.
- **Settings:**
  - Opens from the gear; grouped into Account, My bike, Appearance and More.
  - "Privacy" states the data promise.
  - "About and licences" shows the font licence.
- **Share:** a bottom sheet with a graphite "mileage identity" card, plus
  "Share on WhatsApp" (falls back to the share sheet if WhatsApp isn't
  installed) and "Share".

## Ethical retention

Nothing nags, nothing is invented, and there are no streaks to lose.

- **Milestones (10)**, earned only by real entries: first refuel, first
  checkpoint, first result, 5 refuels, first care logged, first full month,
  very good accuracy, 1,000 km tracked, 25 refuels, 6 months.
  - Each is celebrated once, on Home or on the reveal.
  - Milestones already earned when the app updates count as seen.
- **Discoveries:** one true fact from the log per day. Examples: the best
  measurement, km tracked, this month against the same days of last month,
  the price moving by ₹1 or more, your usual amount.
- **Monthly report and what-if**, as described above.
- **Home-screen widget** (Android): the current km/L and range, or
  "Measuring…" with litres logged, plus a Log refuel button. It updates
  when the data changes, with no background work.
- **App shortcut:** the "Log refuel" shortcut from Phase 3 remains.

## Data

- **Database schema 3:** a `care_records` table. The 2→3 migration is tested
  on a real schema-2 database.
- **Backup format version 2:** adds care records.
  - Version 1 files and account copies still load.
  - An app that reads only version 1 refuses version 2 rather than losing
    care.
  - An unknown care item is skipped.
- **New settings:** care intervals; nickname, registration and owned-since;
  theme; milestones seen; report seen.
- **Account sync:** screen-state settings (milestones seen, report seen,
  sign-in nudge, theme) don't count as "different data". An unchanged
  phone doesn't ask the rider to choose.

## Android

- **Widget:** `MileageWidget.kt`, `res/layout/mileage_widget.xml`,
  `res/xml/mileage_widget_info.xml` and the brand colours in
  `res/values/colors.xml`. The receiver isn't exported.
- **Channel calls:** `shareImage` takes an optional target package
  (WhatsApp); a new `updateWidget` call.

## Fixed along the way

- A snackbar from the last save no longer covers the Save button on the
  next Log refuel.
- The gauge picker's reading and its two chips no longer squeeze each other
  with large text; the chips wrap.
- Button, chip, tooltip and snackbar text now follow the app's type family.
- A measurement whose two checkpoints fall on the same day reads "Wed,
  Dec 9", not "Wed, Dec 9 – Wed, Dec 9".
- With a single result, the trend chart no longer looks like crosshairs:
  ranges are soft rounded bars.

## Tests

- 152 tests, all passing; `flutter analyze` is clean.
- New: `test/data/phase5_data_test.dart` covers:
  - the migration, care storage and backup v2/v1
  - care countdowns
  - milestones not celebrated twice
  - bike details, theme, the monthly report
  - an old account copy staying "up to date"
- New: `test/ui/garage_test.dart` covers:
  - Garage in plain words
  - logging oil and earning a milestone
  - turning an interval off
  - care ticked off at a service
  - nickname and plate
  - the monthly report
  - the widget summary
  - reduced motion
  - Back, including Android's back button
- **Updated UI tests:**
  - the new reveal, Home and gauge
  - Settings behind the gear
  - WhatsApp in the share card
  - the theme switch
  - Insights scrolling
  - Garage and care forms in the "every field labelled" sweep
- `expectPlainWords` allows "drive chain" (bike care) but still catches
  "chain" as an engine word.

## After the owner's review (9 December 2026, released as v3)

The owner answered the ten Phase 5 questions and asked for these changes.
Engine rules are still unchanged. Added packages (approved):
`flutter_local_notifications`, `timezone`, `flutter_timezone`.

- **Range first, one number only when it can be trusted.** Below "Very
  good" accuracy (8 L measured) every screen leads with the range and
  says how much more fuel gives one exact number. At Very good it shows
  the number, with its range under it. This covers Home, the reveal,
  History, Garage, Insights, the monthly report, the share card and the
  home-screen widget.
- **Accuracy in colour:** Rough amber, Good mint, Very good lime, on the
  graphite panels (validated for colour-blind readers). A three-zone
  accuracy scale shows where the rider stands. The reveal's ring and glow
  take the same colour. Light surfaces keep ink text.
- **Honest comparisons:** the reveal says "clearly higher/lower than last
  time" only when the two ranges don't overlap.
- **The what-if** now uses the rider's own best result since the last
  service, only when it is clearly better, as "at least ₹X less". The
  +2 km/L guess is gone.
- **Bike care from the makers:** each listed bike starts from its maker's
  schedule (Hero, Bajaj and TVS read from their own documents; Honda from
  published summaries, marked as such). Each care screen offers the
  maker's schedule and "What many riders do" as one-tap choices.
- **Phone notifications:** papers (15 days before and on the day), a
  service with a day interval (7 days before and on the day), bike care
  with a day interval (on the day), and the monthly report (the 1st, 10
  am). The app asks permission once, after the rider sets a reminder; it
  can be switched off in Settings.
- **Branding:** a new app icon (a lime gauge on graphite, with a themed
  monochrome version), a splash with the mark and wordmark, a notification
  icon, and the mark on Welcome and the share card.
- **Fixed:** a new refuel is dated by the app's clock (the same on a
  phone), so tests and screenshots agree with Home's "this month".
- **Tests:** 163, all passing. New: `notices_test`, care schedules in
  `bike_catalog_test`, the best-result what-if, `phone_reminders_test`
  (care choices, notifications and permission, the switch, the widget's
  colour). Screenshots: 27 screens.

## After v3: the app tour (9 December 2026)

- **A short tour for new riders** (`lib/ui/tour_screen.dart`). Four
  swipeable pages appear right after "Your bike":
  1. log every refuel;
  2. your checkpoint, with the odometer needed only there;
  3. checkpoint to checkpoint;
  4. a range first, then one number.

  Each page names the rider's own checkpoint (e.g. "1 bar" or "a full
  tank"). Skip is on every page but the last, and Back also closes it. It
  is shown once, and only to riders with no refuels, so updating riders
  and restored accounts aren't interrupted. Settings → "Take the tour"
  replays it.
- **The odometer on Log refuel** no longer says just "optional". Away from
  a checkpoint it says "Needed only at your checkpoint (1 bar): the km
  between two checkpoints is what counts."
- Home's checkpoint gauge is now the shared `CheckpointGauge`.
- Tests: 166, all passing. Screenshots: 31 screens (tour pages 28–31).

## v4.1: sharing, rankings and usage stats (9 December 2026)

The owner asked to collect rider data for analytics and leaderboards. They
chose: mileage results with rider names, plus app usage stats; asked once
and off until the rider says yes; and bike models ranked, for now. Package
added (approved): `firebase_analytics`.

- **Sharing and privacy** (Settings, and a one-time offer on Home after
  the first result) has two separate choices, both off at first:
  - "Share my mileage": the rider's chosen name, bike model, mileage
    range, fuel measured and month. Never the phone number, location or
    amounts.
  - "Share how I use the app": screens opened and app problems.
  - "Delete what I've shared" takes it all down.
- **Bike rankings** (Insights): bike models by the real mileage their
  riders measured. Each rider counts once, at Good accuracy or better, and
  a model is ranked once 3 riders share. No rider is named in the app.
- **Usage stats** go to Google Analytics for Firebase, with no advertising
  id; collection is off in the manifest until the rider agrees.
- **Accounts:** signing in by phone keeps a rider's shared record
  (anonymous id linked to the number).
- **Promises reworded:** Welcome says "No ads. You choose what to share";
  Privacy became "Sharing and privacy".
- **Firestore:** new rules for `community/{uid}`, plus an index file.
  `docs/firebase-setup.md` explains switching it all on. Without
  `google-services.json` it stays hidden.
- **Tests:** 176, all passing. New: `community_test` (engine) and
  `sharing_test` (consent, sharing, deleting, rankings, no-cloud builds).
  Screenshots: 34.

## v4.1.1: measure right (9 December 2026)

The owner's feedback on v4.1, and their new measuring rule. Batch 1 of 5.

- **Any refuel with the odometer and gauge starts or ends a measurement**,
  at any level (rule v2, see CLAUDE.md "Measuring rule"). The fuel burned
  is the fuel added plus the change in gauge level, from a per-reading
  table. A "just dropped" tick, pre-ticked at the rider's usual level,
  marks the sharpest readings. The odometer is always on the form, never
  required, and no longer hidden at 0 bars.
- **New readings:** "Ran out" on the gauge picker. "When the last bar
  goes" (0 bars) is a new usual level.
- **Accuracy from the range's width:** Very good within ±10% (the only
  time one number is shown), Good within ±20%, else Rough.
- **Unusual only when the whole range** lies outside the bike's expected
  mileage. Also outside the rider's own (widened 10%) once that is Very
  good.
- **No maths on screen:** the reveal, Home, the tour and "How MeraBiKE
  works" say what to do, never how it's worked out. The reveal leads with
  the mileage since the last service; the measurement's own range sits
  below it.
- **The word "checkpoint" is gone** from every screen.
- **Editing is visible:** every refuel in History has an edit pencil.
- **Bike list:** tank sizes checked against the makers' figures (all
  matched). The TVS manuals gave gauge bars for the Radeon (5, digital
  version) and StaR City+ (6); the list said 4.
- **Data:** schema 4 (`ran_out`, `just_dropped`; old anchors with bars
  become "just dropped"), backup format 3.
- **Tests:** 194, all passing. New engine tests cover readings at
  different levels (hand-checked), 0 bars, ran out, a habit chain that
  must not change, the own-mileage check and the real-data test's
  variants.

## v4.1.2: one place per fact, a tip, pump litres, the makers' gauges (9 December 2026)

Batch 2 of 5, plus idea F moved up by the owner.

- **Home shows one line at a time**, the most important first:
  1. papers due;
  2. a new milestone or last month's report;
  3. an unusual result;
  4. the offers;
  5. bike care;
  6. the tip;
  7. range left;
  8. the day's fact.

  No money on Home any more.
- **Insights shows spend once**, by month. The separate "last 30 days"
  figure is gone; the cost per km and average price stay.
- **Garage's bike card** no longer repeats the mileage.
- **The tip (idea C):** "Fill to the top next time", only while a full tank
  would make the measurement in progress a whole accuracy step better.
- **Litres from the pump (idea E):** an optional field under "Price, fuel
  type and date". When typed, the pump's exact litres are used, and the
  price is worked out from them.
- **The makers' gauges (idea F):** the TVS manuals say where each bar goes
  out (Radeon: 1 bar at about 3 L of 10). Those levels replace "evenly
  spaced bars" for those bikes while the rider keeps the listed tank and
  bar count. A measurement from 1 bar to 3 bars on a Radeon now reads
  54.5 km/L instead of 75.
- **Data:** schema 5 (`pump_litres`), backup format 4.
- **Tests:** 211 at this point.
- **After an outside review (same day):**
  - **Full APK:** 32-bit phones crashed on the arm64-only APK. Release
    APKs now carry 32- and 64-bit ARM (about 41 MB).
  - **No advertising permissions:** Firebase's AD_ID, ad services and
    install-referrer permissions are removed from the manifest.
  - **Rankings:** a model is ranked at 10 riders, not 3. Insights offers
    the rankings only once some model is ranked, so there's no empty or
    broken screen.
  - **Expected mileage per bike:** from each model's claimed (ARAI)
    mileage, 60% of the lowest claim to 115% of the highest, with sources.
  - **A thirsty bike is questioned once:** once a rider's own mileage is
    Very good, it replaces the model's range.
  - **Release key:** the build uses `android/key.properties` when present
    (`docs/release-signing.md`); the owner creates the key.
  - **Tests:** 213, all passing.

## v4.1.3: every commuter bike, each with its own picture (10 December 2026)

Batch 3 of 5. The owner: "7 bars" (their Glamour's gauge) and "make sure
the bike 2D images look very realistic with colours, shape and
everything".

- **27 commuter bikes** from Hero, Honda, Bajaj, TVS and Yamaha (was 8).
  Each has:
  - its tank size;
  - its gauge bar count, with its source; guesses are marked as guesses;
  - the maker's gauge levels where a manual gives them (now also the
    Raider 125);
  - an expected-mileage range from the claimed and road-tested figures,
    with sources;
  - the maker's care schedule where the manual was read.
- **Nine bikes have no maker schedule yet:** Passion Plus, Glamour X, Shine
  100 / 100 DX, Livo, Unicorn, SP 160, Platina 110 and FZ-S. Their care
  starts from typical intervals and says so.
- **The Glamour's gauge has 7 bars** (the owner's own count; the manual's
  picture agrees).
- **Ranges follow the list:** a bike set up earlier kept the range from
  its setup day. It now follows the list at every launch
  (`withCatalogModel`); an unlisted bike keeps its own.
- **Each bike has its own picture**, drawn in code from its look in
  `bikes.json`: headlamp, tank, seat, tail, wheels, disc, exhaust,
  shocks, guard, DRL, chrome, carrier and paint.
  - The pictures are realistic and in colour: glossy paint with
    highlights, chrome, black alloy or chrome spoke wheels, tyres with
    tread, a finned engine, a drilled disc with its red caliper, and lit
    lamps.
  - They are our own drawings: no logos, badges or decals.
- **Where the pictures show:**
  - Home's top left, beside the bike's name;
  - Garage's bike card;
  - the bike picker;
  - the preview under "Your bike".
- **A bike picker:** a full screen with a search box, the bikes grouped by
  maker, each with its picture, and "My bike isn't listed" on top.
- **The rider's own colour:** Garage → bike details → Colour has 14
  colours plus "Its usual colour" (setting `bikePaint`).
- **Tests:** 216, all passing.
  `tool/screenshots/bike_art_test.dart` renders every bike for review.

## v4.1.4: the owner's feedback on v4.1.3 (19 December 2026)

Built from the owner's review of v4.1.3 and their answers to six
questions.

- **The odometer, at the start and at the end.**
  - Log refuel says why it matters: "Your mileage needs the odometer now
    and at a later refuel."
  - A first refuel saved without the odometer and gauge asks once: "Add
    them" or "Save without".
  - The tour's second page says the same.
- **An odometer reading at any time** (owner: "whatever the latest
  odometer is"):
  - "Update odometer": the reading, plus the gauge if the rider likes;
  - it opens from Home's Odometer tile and from a tip ("Tip: add today's
    odometer") once the last reading is 3 or more days old while
    measuring;
  - stored as a refuel of ₹0 (`RefuelEntry.isReading`), so no schema
    change;
  - with the gauge it can end a measurement: no fuel is added, so the
    measuring rule is unchanged;
  - it never counts as a refuel in counts, spend, prices or milestones
    (`log.fills`).
- **"How MeraBiKE works" is gone** from Settings (the tour covers it).
- **Home fills the space below the main card** with four tiles:
  - this month's spend (owner: OK to show money on Home);
  - the petrol price, with a tap to enter your own;
  - the odometer, with Update;
  - the range left while measuring, else the last refuel.
  The range left moved from the one line to its tile, so it shows in one
  place only.
- **Petrol price by city:** setup asks for the city.
  - 14 cities' regular petrol prices, as published on 18–19 December 2026
    (`assets/fuel_prices.json`).
  - A city's price starts the first refuel until the rider pays their own.
    Home's Petrol tile shows the city and the date the price was read.
- **History:**
  - "Log refuel" and "Log a service" at the top;
  - the bike "eats" the latest fill: it rides in, gulps a drop, and
    "+1.4 L" rises; it replays when tapped;
  - the log scrolls in its own box;
  - a chart of the last 8 refuels.
  Home's floating Log refuel button is hidden on History (it has its own).
- **Insights drills down:** tap a month for its weeks (1–7, 8–14, …), then
  a week for its days. Crumbs lead back ("All months › Nov 2026 ›
  8–14 Nov").
- **Milestones get a confetti blast:**
  - full screen, the badge on graphite, drawn in code (no package);
  - from Home's "Celebrate", and by tapping an earned badge in Garage;
  - with "Remove animations" the confetti simply shows, settled.
- **A loading screen at every launch:**
  - 1.5 s; a tap skips it;
  - the rider's bike, a lime bar and one tip, "Did you know?";
  - 13 tips about features riders may miss: the app-icon shortcut, the
    widget, fixing a refuel, a missed refuel, updating the odometer, the
    drill-down, the bike's colour (removed in v4.1.5), WhatsApp share,
    refuelling as a bar drops, replaying a badge, paper reminders, dark
    mode, your own price;
  - one more tip, about sign-in, only when the cloud is set up.
- **Setup asks the rider's name and city** ("About you"; also in
  Settings).
- **Pointers at Home's buttons after the tour:** Log refuel, the
  odometer, Garage. Skip ends them. Riders who saw the tour before get
  them once.
- **Collecting riders' logs** (owner: "please grant permission to track
  your logs for better improvements"):
  - Setup asks once, in plain words: "Please allow MeraBiKE to collect
    your logs". It lists what is collected (name, city, bike, refuels,
    readings, mileage, app use) and what never is (phone number, number
    plate, location). The rider chooses **Allow** or **Not now**.
  - Allow sends the logs to Firestore `riderLogs/{uid}`, replaced on every
    change. It also turns on usage stats.
  - Settings → Sharing and privacy has the switch "Help improve MeraBiKE".
    Turning it off deletes what was sent, as does "Delete what I've
    shared".
  - It works from APK installs, but only once the Firebase project is set
    up and `google-services.json` is in the build. Until then the question
    is hidden, like sign-in. New rules: `firebase/firestore.rules`.
- **In-app feedback:** Settings → Send feedback, saved to Firestore
  `feedback` with the rider's name, bike and the app version. Shown only
  when the cloud is set up.
- **Not done yet:** the new bike picture waits for the owner's image.
  (Done in v4.1.5.)
- **Tests:** 229, all passing. The screenshot tool renders 52 screens.

## v4.1.5: the owner's bike pictures (19 December 2026)

The owner sent two images: one for bikes below 150 cc, one for 150 cc and
above. They replace the pictures drawn in code.

- **Two real-looking pictures:**
  - below 150 cc: a black commuter with red graphics;
  - 150 cc and above: a black retro roadster with a cream tank panel.
  - Both already had transparent backgrounds. They are trimmed to the
    bike and scaled to the same height and ground line (1050×700 WebP,
    about 135 KB each). Neither has a logo, badge or text.
- **Which bike gets which:**
  - Each listed model now has its engine size (`cc`) in `bikes.json`.
  - Only the Honda Unicorn and SP 160 (162.71 cc) are 150 cc or more.
  - The Pulsar 150 (149.5 cc) and FZ-S Fi (149 cc) get the commuter
    picture.
- **Unlisted bikes ask "Engine size"** in "Your bike" (Below 150 cc / 150
  cc or more). The answer picks the picture and syncs with the bike's
  data.
- **The colour choice is gone** (Garage → bike details → Colour), with its
  loading-screen tip: a photo can't be recoloured.
- **On dark panels** a soft light sits behind the bike, so the black bikes
  stand out.
- **History's strip:** the bike parks further left and the litres float
  up beside it, where the drop was.
- The loading screen decodes both pictures while it shows, so Home's
  appears at once.
- **Tests:** 229, all passing (the drawn-look tests became engine-size
  tests, and the colour test became a picture-choice test).
  - The screenshot tool renders 53 screens; the new one is an unlisted
    bike with "150 cc or more".
  - It now waits for pictures to decode before each shot.
  - Its "Send feedback" shot was showing Settings because the tap missed;
    fixed.
