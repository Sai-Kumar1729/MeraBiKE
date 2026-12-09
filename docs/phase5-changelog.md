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
