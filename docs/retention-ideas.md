# Why riders keep MeraBiKE after the first result

A brainstorm with the owner, 19 December 2026. Nothing here is decided or
built. We'll choose from this list together with the owner's feedback from
testing v4.1.3.

## The problem

Once a rider knows their mileage, why open the app again, or keep it
installed?

## The answer in one line

Mileage isn't measured once. It changes with service, tyre pressure, the
drive chain, fuel (E20), the season and wear. Riders already refuel 2–3
times a week, so the habit exists. The app must give something back at each
refuel, and be the first thing a rider reaches for at the rare big moments.

## The owner's answers

1. **Who first:** daily commuters. Delivery and taxi-bike riders come later.
2. **Money:** mostly free until there's a large customer base. No ads. A
   helpful referral (for example, insurance renewal) can be discussed then.
3. **Bringing back the mileage-drop checklist and the pump comparison:** not
   answered yet. The owner parked both earlier ("wait").

## What riders worry about, by how often it comes up

| How often | The worry | What MeraBiKE could do |
|---|---|---|
| Every refuel | "How much should I put in? Will I make it?" | **Trip planner:** type "150 km", get "fill ₹420", from the rider's own mileage |
| Every refuel | "Is this pump cheating me?" | Pump comparison (parked by the owner) |
| When mileage changes | "Why is my mileage down?" | **Drop alert plus what to check:** tyre pressure, drive chain, air filter, service. Also before/after tests, e.g. "Tyres inflated: mileage up 6%" |
| Monthly | "Where does my bike money go?" | **Bike ledger:** service bills, parts, EMI, insurance, fines and parking, giving the true cost per month and per km |
| Daily (delivery riders) | "Did I earn after fuel?" | Earnings minus fuel, per day (later: commuters come first) |
| Anytime | Camera fines nobody tells you about. They surface when insurance renewal or selling the bike gets blocked | **"Check my fines":** opens the government's Parivahan e-challan site with the rider's number (no scraping) |
| Yearly | Insurance, PUC, service | Already built. Add licence and RC renewal dates |
| Rare, urgent | Breakdown, accident, theft | **Help card:** insurer's and maker's roadside numbers, 112, simple steps, and chassis and engine numbers saved on the phone |
| Once, at the end | Selling the bike | **Bike logbook:** service and mileage history to show buyers |

## Top 5, for daily commuters

1. **Mileage health watch:** a drop alert, what to check, and before/after
   tests. It uses data we already collect, and it turns "measured once" into
   "watching my bike". It needs the parked checklist brought back.
2. **Bike ledger:** every bike expense becomes a reason to open the app, not
   just fuel.
3. **Trip planner:** useful at every refuel, and quick to build.
4. **Bike logbook for resale:** a reason to keep logging for years, because
   a full history helps get a better price. It's the rider's own record, so
   call it a logbook, not "certified".
5. **Help card and fine check:** little to build, and it's the "don't
   uninstall this" reason. Every phone number must be checked against
   official sources before release.

## What to skip, and why

- **Parking spot finder:** needs location, and we promise no GPS.
- **Ride tracking, navigation, crash detection:** crowded, and
  `docs/competitor-analysis.md` says to stay away.
- **Storing RC and licence documents:** DigiLocker and mParivahan already
  do this officially.
- **Petrol price updates:** prices barely move.
- **Social feeds and streaks:** they break the "no pressure" rule.

## Rules every idea must keep

- **Every new screen passes the owner's test:** no clutter, no jargon, no
  red warnings on a first screen. New features live where they belong
  (most in Garage), not on Home.
- **Offline and private:** no GPS, no ads, no account needed.
- **Honest:** nothing guessed or invented. Ranges, not false precision.
- **Packages:** ask the owner before adding any.
