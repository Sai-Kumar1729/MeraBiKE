# MeraBiKE Phase 5: product audit and design direction

December 2026. The audit, research and design direction behind Phase 5
("make it a product people love"). Competitor facts beyond this page are in
`docs/competitor-analysis.md` (November 2026).

## 1. Audit of the Phase 4 app

Read from the source and from rendered screens (`tool/screenshots/`, real
Roboto fonts, phone-sized).

**What works and must stay**

- The engine: anchors, chains, the honest band, confidence from litres,
  the fence, services, rollover. 118 tests, all green. Untouched in Phase 5.
- Offline first; the account is optional; plain words; every number field
  labelled; no ads, analytics or GPS.
- The everyday refuel is already short: amount chip, gauge, Save.

**Visual weaknesses (Phase 4 screens)**

| Screen | Problem |
|---|---|
| All | Default Material 3 teal from a seed colour: looks like a template; no typeface, no identity, no light/dark personality |
| Welcome | A small stock icon, a large empty middle, one sentence; nothing says "premium" or "private" |
| Home, new rider | A text card of three numbered steps plus a duplicate button and FAB |
| Home, measuring | A plain progress circle in litres with no target; separate list tiles for range and the unusual result |
| Home, result | The headline is a range ("29.5–35.2 km/L"), not a number; no spend, no last refuel, no next step |
| Log refuel | Eight gauge chips over three rows; "Didn't look" preselected; the Save button sits mid-screen rather than under the thumb |
| Reveal | Flat teal page, a generic sparkle icon, no explanation of how the number was made |
| History | Dense cards; checkpoints only marked by a flag icon |
| Insights | Two cramped tiles; a single result draws as a crosshair (its range a hairline); spend is a bar list |
| Settings | A flat list; reminders are a form, not a timeline |

**Gaps against the brief**

- No garage: the bike is one line in Settings, with no odometer, history,
  papers or identity.
- Care is one "service every N km/days" plus insurance and PUC dates; no
  oil, chain, air filter, brakes, tyres or battery.
- No progress beyond the current measurement: no milestones, no monthly
  report, no discoveries.
- No light/dark choice (follows the system only).
- The share card is a plain teal box; no WhatsApp shortcut.
- No home-screen widget (only the long-press shortcut).

## 2. Research summary

**Fuel and vehicle apps** (see `competitor-analysis.md` for sources)

| App | Pattern worth learning | What users dislike |
|---|---|---|
| Fuelio | No account; free backup; cost charts by month and category | "It is an estimate": full tanks needed for accuracy; backups found empty |
| Drivvo | Reminders by km and date; expense categories | Ads, including full-screen; paid export; account required |
| Simply Auto | Economy by fuel brand, octane and station; maintenance log | Tiered GOLD/PLATINUM paywalls |
| Fuelly | Web and app in sync; cost per mile front and centre | Car-centric; premium tier for basics |
| Spritmonitor | 1M+ vehicles in a community: same-model averages | Web-first, dense tables; full-to-full only |
| RoadBee (India) | Camera logging, papers reminders, same-bike comparison, recap cards | Account and location required; ads; mileage analysis paywalled |

All of them compute between full tanks, and none shows uncertainty. The
dashboards are tables of numbers; none makes the first result feel like an
event.

**Patterns from outside the category** (patterns, not looks)

| Product | Pattern | MeraBiKE use |
|---|---|---|
| Apple Fitness | Closing a ring as the reward; one glanceable figure | The reveal closes a ring: the measurement is complete |
| Strava | Achievements earned by real activity; shareable result cards | Milestones from the log only; the mileage card |
| Nike Run Club | Monthly recap; personal bests | Monthly report; "best measurement" discovery |
| Revolut | Money as one clear figure with a plain explanation | ₹/km and monthly spend lead Insights |
| Google Wallet | A card that feels like an object you own | The bike's garage card; the share card |
| Duolingo | Immediate, satisfying feedback on every action | A distinct response to each kind of refuel; haptics |
| Linear | Restraint: one accent, dense but calm, fast | One lime accent; graphite; no decoration |
| Spotify | Dark-first, bold type, colour used sparingly | Graphite hero panel in both themes |

## 3. Design direction: "the instrument cluster"

MeraBiKE should feel like a well-made motorcycle dashboard: graphite, one
electric lime accent, big confident numbers, nothing loud.

- **Graphite hero panel in both themes.** The main figure always sits on a
  dark "cluster" panel with a faint lime glow; the rest of the app is calm
  warm-white (light) or graphite (dark).
- **One accent.** Lime marks the rider's progress and the main action
  (Log refuel, Save, Share). It is never used for data series or warnings.
- **Numbers in a condensed road-sign face.** Barlow Semi Condensed (SIL
  OFL) for figures and headings; Roboto, Android's own, for body text.
  Barlow has no ₹, so the ₹ sign is set in Roboto, slightly smaller.
- **Honesty is the brand.** The headline is the measured km/L; the range
  sits right under it; accuracy is a three-step meter. Estimates are always
  labelled as estimates; what-ifs as what-ifs.
- **Progress you can see.** Rings and meters show how close the next result
  is; milestones and a monthly report show the bike's history growing.

### Colour tokens

| Role | Light | Dark |
|---|---|---|
| Page | `#F4F3EE` warm neutral | `#0E1011` graphite |
| Card | `#FFFFFF` | `#16191B` |
| Container / high / highest | `#EDECE6` / `#E5E4DD` / `#DCDBD3` | `#1C2023` / `#23282B` / `#2B3034` |
| Text / secondary text | `#14171A` / `#5B605C` | `#ECEDEA` / `#A5ABA6` |
| Hairline / outline | `#E2E1DA` / `#C9C8BF` | `#262A2D` / `#3A4045` |
| Brand lime (fills, rings) | `#C8F03C`, text on it `#11140A` | same |
| Accent text and controls | racing green `#3B6A0F` | lime `#C8F03C` |
| Cluster panel | `#121517` with lime glow | `#15191B` with a lime hairline |
| Attention (unusual, overdue) | text `#A9431D`, tint `#FBE6DC` | text `#F4A27E`, tint `#3D2418` |
| Caution (due soon) | text `#8A5A00`, tint `#FBF0D6` | text `#F5C46A`, tint `#33290F` |

Charts keep the reference **data blue** (`#2A78D6` light, `#3987E5` dark),
with "unusual" in status coral `#F18A59` drawn hollow and labelled, and
"ignored" in grey. Validated with the dataviz validator against the card
surfaces `#FFFFFF` and `#16191B`: blue and coral pass CVD separation
(ΔE 24.5 light / 23.4 dark) and the normal-vision floor. Light-mode coral is
under 3:1 contrast, so it always carries a label and the values list. In
dark mode coral sits above the categorical lightness band; that check is
for series colours, and coral is a status colour (never a series), so it
stays. Lime or racing green can't be the series: green against coral fails
colour-blind separation (ΔE 2.6).

### Type scale

| Token | Face | Size / weight |
|---|---|---|
| hero figure | Barlow SC | 76 / 700 (reveal), 64 / 700 (Home) |
| display | Barlow SC | 44 / 700 |
| headline L / M / S | Barlow SC | 32 / 28 / 24, 600 |
| title L | Barlow SC | 22 / 600 |
| title M / S | Roboto | 16 / 14, 500 |
| body L / M / S | Roboto | 16 / 14 / 12.5, 400 |
| label L / M / S | Roboto | 14 / 12 / 11, 600 |
| eyebrow | Roboto | 11.5 / 700, +1.2 tracking, capitals |

Tabular figures for columns, axes and the counting-up number only.

### Space, shape, depth, motion

- 4-point grid: 4, 8, 12, 16, 20, 24, 32, 40. Screen margin 20; card padding
  20; 12 between cards.
- Radii: 10 chips, 14 inputs, 16 buttons, 22 cards, 28 hero and sheets.
- Depth by tone, not shadow: light cards get one soft shadow; dark cards a
  hairline. Only the hero panel has a deeper shadow (light theme).
- Motion: 150 ms presses, 250 ms state changes, 400 ms entrances, about
  1.4 s for the reveal; ease-out for entrances. Android's "Remove
  animations" setting turns every non-essential animation off; nothing a
  rider waits on is animated.

### Components

Cluster panel, card, eyebrow label, stat tile, accuracy meter (three
segments), range bar, measuring ring, fuel-gauge picker, bike illustration,
lime action button, status pill, attention row, empty state, milestone
badge, counting number.

## 4. Information architecture

Tabs: **Home · History · Insights · Garage**, with a lime "Log refuel" button
on the first three. Settings (account, appearance, how it works, Advanced)
opens from the gear on Home and Garage. The bike, the checkpoint habit,
care, papers and milestones move into Garage.

| Question | Where it is answered |
|---|---|
| What mileage does my bike give? | Home cluster: the km/L figure, range and accuracy |
| Is a measurement running? | Home cluster: the ring and "appears at your next 1-bar refuel" |
| What have I spent? | Home: ₹/km and this month; Insights: months, prices, what-ifs |
| When do I refuel next? | Home: km left (approximate) and the checkpoint level |
| What should I do next? | Home: at most a few short attention rows, only when something needs doing |

## 5. Scope decisions for Phase 5

**Built:** the design system; every screen restyled; a new Home, reveal,
Log refuel, Insights and Garage; Bike care (oil, chain, air filter, brakes,
tyres, battery) with km and date intervals; milestones; discoveries; a
monthly report; the identity share card with a WhatsApp shortcut; a theme
choice; a home-screen widget. No new packages.

**Not built, and why**

- **Several bikes**: storage, backup, sync and every screen assume one bike.
  Needs its own phase and the owner's go-ahead.
- **Same-bike benchmark**: needs a backend that collects results with
  consent, a minimum sample per model, and a published method. Nothing is
  shown until that exists; no made-up numbers.
- **Bike photo**: needs an image picker; the illustration stands in.
- **Notifications**: need a package (owner's rule); reminders stay in-app
  and on the widget.
- **Diagnosing a mileage drop, per-pump comparison**: the owner said wait.

## 6. After the owner's review (December 2026)

- **Range first.** The headline is the range ("40.6–54.9 km/L") until the
  accuracy is Very good; only then one number, with the range under it.
  A note says how much more fuel to a checkpoint gives one number.
- **Accuracy colours, on graphite only:**

  | Accuracy | Colour |
  |---|---|
  | Rough | amber #F7A440 |
  | Good | mint #62C29A |
  | Very good | lime #C8F03C |

  - Checked with the dataviz validator against the panel #1A1F21: CVD ΔE
    10.2, normal vision 19.9, contrast passes. An amber/yellow/lime set
    failed (normal-vision ΔE 7.6), and so did every three-colour set on
    the light surfaces. On light surfaces text stays ink and the meter's
    filled segments carry the level.
  - This is the one place lime acts as a status colour. It stays off
    charts.
- **The mark:** a 270° gauge, lime filled about three-quarters of the way,
  a white needle and a lime hub on graphite. It is the app icon (adaptive,
  with a monochrome layer for themed icons), the splash with the
  "Mera**BiKE**" wordmark ("BiKE" in lime), the notification icon in
  white, and `BrandMark` on Welcome and the share card. Riders recognise
  a fuel gauge, and the icon reads as "mileage" without words.
