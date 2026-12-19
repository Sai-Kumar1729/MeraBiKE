import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  group('full-to-full', () {
    LogBuilder fullToFull() => LogBuilder()
      ..fullAnchor('f1', odo: 20000, amount: 500)
      ..fill('m1', 300)
      ..fullAnchor('f2', odo: 20300, amount: 300);

    test('start fill not counted, end fill counted, U = 0.15 L', () {
      final chain = analyzeLog(fullToFull().entries, testBike).chains.first;
      expect(chain.status, ChainStatus.closed);
      expect(chain.startReading.afterFill, isTrue);
      expect(ids(chain.countedFills), ['m1', 'f2']);
      expect(chain.litres, closeTo(6, 1e-9));
      expect(chain.distanceKm, 300);
      expect(chain.kmpl, closeTo(50, 1e-9));
      const u = math.sqrt2 * 0.15; // two FULL readings at ±0.15 L each
      expect(chain.uncertaintyLitres, closeTo(u, 1e-9));
      expect(chain.band!.low, closeTo(300 / (6 + u), 1e-9));
      expect(chain.band!.high, closeTo(300 / (6 - u), 1e-9));
      // ±3.5%: two precise readings make even 6 L Very good.
      expect(chain.spread, closeTo(u * 6 / (36 - u * u), 1e-9));
      expect(chain.confidence, Confidence.high);
    });

    test('the closing FULL anchor opens the next full chain at 0 L', () {
      final next = analyzeLog(fullToFull().entries, testBike).chains[1];
      expect(next.status, ChainStatus.open);
      expect(next.start.id, 'f2');
      expect(next.litres, 0);
    });

    test('a bars anchor after a FULL anchor closes it, counting the level '
        'drop', () {
      // f2 is full (10 L after its fill); a1 reads 1 bar just dropped:
      // 1 × (10 ÷ 6) = 1.67 L. Burned = 2 L added + 10 − 1.67 = 10.33 L.
      final log = fullToFull()
        ..fill('m2', 200)
        ..barsAnchor('a1', odo: 20817, bars: 1, amount: 100);
      final chains = analyzeLog(log.entries, testBike).chains;
      final chain = chains[1];
      expect(chain.status, ChainStatus.closed);
      expect(ids(chain.countedFills), ['m2'], reason: 'neither end fill');
      expect(chain.addedLitres, closeTo(2, 1e-9));
      const end = 10 / 6;
      expect(chain.litres, closeTo(2 + 10 - end, 1e-9));
      expect(chain.kmpl, closeTo(517 / (12 - end), 1e-9));
      final u = math.sqrt(0.15 * 0.15 + 0.5 * 0.5);
      expect(chain.uncertaintyLitres, closeTo(u, 1e-9));
      expect(chains[2].start.id, 'a1');
      expect(chains[2].status, ChainStatus.open);
    });
  });

  group('service events', () {
    test('a service ends the open chain without a result', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 200)
        ..fill('m1', 300)
        ..service('s1', odo: 1150, note: 'oil change')
        ..fill('m2', 150)
        ..barsAnchor('a2', odo: 1200, bars: 1, amount: 100)
        ..fill('m3', 400)
        ..barsAnchor('a3', odo: 1500, bars: 1, amount: 100);
      final analysis = analyzeLog(log.entries, testBike);

      final broken = analysis.chains[0];
      expect(broken.status, ChainStatus.broken);
      expect(broken.breakReason, BreakReason.service);
      expect(broken.brokenBy?.id, 's1');
      expect(broken.end, isNull);
      expect(broken.kmpl, isNull);
      expect(broken.litres, closeTo(5, 1e-9), reason: 'logged so far');

      expect(ids(analysis.unchained), ['m2']);
      final after = analysis.chains[1];
      expect(after.status, ChainStatus.closed);
      expect(ids(after.countedFills), ['a2', 'm3']);
      expect(after.kmpl, closeTo(60, 1e-9));

      expect(analysis.periods, hasLength(2));
      expect(analysis.periods[0].estimate, isNull);
      expect(analysis.periods[1].startedBy?.id, 's1');
      expect(analysis.current!.kmpl, closeTo(60, 1e-9));
    });

    test('results before and after a service are never averaged', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
        ..fill('m1', 400)
        ..barsAnchor('a2', odo: 1225, bars: 1, amount: 100) // 225 km / 5 L
        ..service('s1', odo: 1250)
        ..barsAnchor('a3', odo: 1300, bars: 1, amount: 100)
        ..fill('m2', 400)
        ..barsAnchor('a4', odo: 1600, bars: 1, amount: 100); // 300 km / 5 L
      final analysis = analyzeLog(log.entries, testBike);

      expect(analysis.periods[0].estimate!.kmpl, closeTo(45, 1e-9));
      expect(analysis.current!.kmpl, closeTo(60, 1e-9));
      expect(analysis.current!.chains.map((c) => c.id), [
        'a3',
      ], reason: 'not 52.5 km/L, the cross-service average');
      expect(analysis.chains[1].breakReason, BreakReason.service);
    });
  });

  group('plausibility fence (40–70 km/L)', () {
    // 400 km on 4 L = 100 km/L: a refuel is missing.
    LogBuilder missedRefuel() => LogBuilder()
      ..barsAnchor('a1', odo: 10000, bars: 1, amount: 100)
      ..fill('m1', 300)
      ..barsAnchor('a2', odo: 10400, bars: 1, amount: 100);

    test('above the range: flagged, and not in the estimate', () {
      final analysis = analyzeLog(missedRefuel().entries, testBike);
      final chain = analysis.chains.first;
      expect(chain.status, ChainStatus.flagged);
      expect(chain.plausibility, Plausibility.aboveRange);
      expect(chain.kmpl, closeTo(100, 1e-9));
      expect(analysis.current, isNull);
    });

    test('"Missed a refuel?": adding the amount brings it back in range', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 10000, bars: 1, amount: 100)
        ..fill('m1', 300)
        ..fill('missed', 400) // amount + date only
        ..barsAnchor('a2', odo: 10400, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, testBike).chains.first;
      expect(chain.status, ChainStatus.closed);
      expect(chain.kmpl, closeTo(50, 1e-9));
    });

    test('"Bike may need service": accepted, so it counts', () {
      final analysis = analyzeLog(
        missedRefuel().entries,
        testBike,
        decisions: const [
          ChainDecision(
            startEntryId: 'a1',
            endEntryId: 'a2',
            kind: ChainDecisionKind.accept,
          ),
        ],
      );
      final chain = analysis.chains.first;
      expect(chain.status, ChainStatus.closed);
      expect(chain.plausibility, Plausibility.aboveRange);
      expect(chain.decision, ChainDecisionKind.accept);
      expect(analysis.current!.kmpl, closeTo(100, 1e-9));
    });

    test('"Discard chain": discarded, never counted', () {
      final analysis = analyzeLog(
        missedRefuel().entries,
        testBike,
        decisions: const [
          ChainDecision(
            startEntryId: 'a1',
            endEntryId: 'a2',
            kind: ChainDecisionKind.discard,
          ),
        ],
      );
      expect(analysis.chains.first.status, ChainStatus.discarded);
      expect(analysis.current, isNull);
    });

    test('a decision for different anchors does not apply', () {
      final chain = analyzeLog(
        missedRefuel().entries,
        testBike,
        decisions: const [
          ChainDecision(
            startEntryId: 'a1',
            endEntryId: 'deleted',
            kind: ChainDecisionKind.discard,
          ),
        ],
      ).chains.first;
      expect(chain.status, ChainStatus.flagged);
    });

    test('a short result just past the edge is not Unusual while its range '
        'overlaps the bike\'s', () {
      // 150 km on 2 L = 75 km/L, but the range is 55.4–116.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 10000, bars: 1, amount: 100)
        ..fill('m1', 100)
        ..barsAnchor('a2', odo: 10150, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, testBike).chains.first;
      expect(chain.kmpl, closeTo(75, 1e-9));
      expect(chain.band!.low, lessThan(70));
      expect(chain.status, ChainStatus.closed);
      expect(chain.plausibility, Plausibility.inRange);
    });

    test('below the range is flagged too', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 10000, bars: 1, amount: 100)
        ..fill('m1', 900)
        ..barsAnchor('a2', odo: 10200, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, testBike).chains.first;
      expect(chain.status, ChainStatus.flagged);
      expect(chain.plausibility, Plausibility.belowRange);
      expect(chain.flagBasis, FlagBasis.bikeModel);
      expect(chain.kmpl, closeTo(20, 1e-9));
    });
  });

  group("the rider's own mileage (once Very good)", () {
    // a1 → a2: 450 km on 9 L = 50 km/L, 46.4–54.3, Very good.
    LogBuilder settled() => LogBuilder()
      ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
      ..fill('m1', 800)
      ..barsAnchor('a2', odo: 1450, bars: 1, amount: 100);

    test('a result wholly above it is Unusual, though not for the bike', () {
      // Own range 46.4–54.3, widened by 10% for ride-to-ride differences:
      // up to 59.7. a2 → a3: 380 km on 5 L = 76 km/L, 66.6–88.5: all above
      // 59.7, yet it still overlaps the bike's 40–70.
      final log = settled()
        ..fill('m2', 400)
        ..barsAnchor('a3', odo: 1830, bars: 1, amount: 100);
      final analysis = analyzeLog(log.entries, testBike);
      final chain = analysis.chains[1];
      expect(chain.kmpl, closeTo(76, 1e-9));
      expect(chain.status, ChainStatus.flagged);
      expect(chain.plausibility, Plausibility.aboveRange);
      expect(chain.flagBasis, FlagBasis.ownMileage);
      expect(analysis.current!.chains.map((c) => c.id), ['a1']);
    });

    test('a result whose range overlaps it (widened) counts', () {
      // 240 km on 4 L = 60 km/L, 51.0–72.9: overlaps 41.7–59.7.
      final log = settled()
        ..fill('m2', 300)
        ..barsAnchor('a3', odo: 1690, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, testBike).chains[1];
      expect(chain.status, ChainStatus.closed);
      expect(chain.flagBasis, isNull);
    });

    test('a bike that really is thirstier than its model is questioned once, '
        'not on every measurement', () {
      // a1 → a2: 270 km on 9 L = 30 km/L, 27.8–32.6: wholly below the
      // bike's 40, so Unusual. The rider keeps it ("my bike may need
      // attention"): their own mileage is now Very good.
      // a2 → a3: 180 km on 6 L = 30 km/L, 26.8–34.0: still below 40, but
      // inside their own range widened (25.0–35.9), which now replaces the
      // model's: it counts.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
        ..fill('m1', 800)
        ..barsAnchor('a2', odo: 1270, bars: 1, amount: 100)
        ..fill('m2', 500)
        ..barsAnchor('a3', odo: 1450, bars: 1, amount: 100);
      const keep = ChainDecision(
        startEntryId: 'a1',
        endEntryId: 'a2',
        kind: ChainDecisionKind.accept,
      );

      final before = analyzeLog(log.entries, testBike);
      expect(before.chains[0].status, ChainStatus.flagged);
      expect(before.chains[0].flagBasis, FlagBasis.bikeModel);
      // Not kept yet: nothing to compare with, so the bike's range decides.
      expect(before.chains[1].status, ChainStatus.flagged);

      final after = analyzeLog(log.entries, testBike, decisions: [keep]);
      expect(after.chains[0].status, ChainStatus.closed);
      expect(after.chains[1].kmpl, closeTo(30, 1e-9));
      expect(after.chains[1].status, ChainStatus.closed);
      expect(after.chains[1].flagBasis, isNull);
      expect(after.current!.kmpl, closeTo(30, 1e-9));
    });

    test('before the own mileage is Very good, only the bike range counts', () {
      // a1 → a2: 250 km on 5 L (Good); then 340 km on 5 L = 68 km/L.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
        ..fill('m1', 400)
        ..barsAnchor('a2', odo: 1250, bars: 1, amount: 100)
        ..fill('m2', 400)
        ..barsAnchor('a3', odo: 1590, bars: 1, amount: 100);
      final analysis = analyzeLog(log.entries, testBike);
      expect(analysis.chains[0].confidence, Confidence.medium);
      expect(analysis.chains[1].status, ChainStatus.closed);
    });
  });

  group('refuels that are not anchors', () {
    test('a gauge reading alone, or an odometer alone, does not close a '
        'measurement', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 5000, bars: 1, amount: 200)
        ..fill('m1', 300, bars: 3) // gauge, no odometer
        ..fill('m2', 250, odo: 5120); // odometer, no gauge
      final analysis = analyzeLog(log.entries, testBike);

      expect(analysis.chains, hasLength(1));
      final chain = analysis.openChain!;
      expect(chain.end, isNull);
      expect(ids(chain.countedFills), ['a1', 'm1', 'm2']);
      expect(chain.litres, closeTo(7.5, 1e-9));
      expect(chain.distanceKm, 120);
      expect(chain.kmpl, isNull);
      expect(chain.band, isNull);
      // Ending now at a just-dropped reading at the same level: ±0.71 L on
      // 7.5 L, about 9.5%.
      expect(chain.projectedSpread(0.5), closeTo(0.0951, 0.0001));
      expect(analysis.current, isNull);
    });
  });

  group('any two anchors make a measurement (owner, Dec 2026)', () {
    // The owner's bike: 10 L, 5 bars, so one bar is 2 L.
    final glamour = Bike(
      model: 'Hero Glamour',
      tankLitres: 10,
      gaugeBars: 5,
      expectedKmplMin: 30,
      expectedKmplMax: 80,
    );

    test('1 bar just dropped → 3 bars: the level rise is taken off', () {
      // Checked by hand: start 1 × 2 = 2 L ± 0.5; end (3 − ½) × 2 = 5 L ± 1.
      // Added 5 + 2 = 7 L, burned 7 + 2 − 5 = 4 L: 200 km ÷ 4 L = 50 km/L.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 20000, bars: 1, amount: 500)
        ..fill('m1', 200)
        ..barsAnchor(
          'a2',
          odo: 20200,
          bars: 3,
          amount: 100,
          justDropped: false,
        );
      final chain = analyzeLog(log.entries, glamour).chains.first;
      expect(chain.status, ChainStatus.closed);
      expect(chain.startReading.litres, 2);
      expect(chain.startReading.uncertaintyLitres, 0.5);
      expect(chain.endReading!.litres, 5);
      expect(chain.endReading!.uncertaintyLitres, 1);
      expect(ids(chain.countedFills), ['a1', 'm1']);
      expect(chain.addedLitres, closeTo(7, 1e-9));
      expect(chain.litres, closeTo(4, 1e-9));
      expect(chain.kmpl, closeTo(50, 1e-9));
      expect(chain.uncertaintyLitres, closeTo(math.sqrt(1.25), 1e-9));
      expect(chain.band!.low, closeTo(39.08, 0.01));
      expect(chain.band!.high, closeTo(69.40, 0.01));
      expect(chain.spread, closeTo(0.303, 0.001)); // ±30%: Rough
      expect(chain.confidence, Confidence.low);
    });

    test('without the half-bar correction it would read 66.7 km/L', () {
      // The same 3 bars, but just dropped: 3 × 2 = 6 L.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 20000, bars: 1, amount: 500)
        ..fill('m1', 200)
        ..barsAnchor('a2', odo: 20200, bars: 3, amount: 100);
      final chain = analyzeLog(log.entries, glamour).chains.first;
      expect(chain.litres, closeTo(3, 1e-9));
      expect(chain.kmpl, closeTo(66.67, 0.01));
    });

    test('0 bars (not just dropped) at the start: ¼ bar ± ¼ bar', () {
      // Start 0.5 L ± 0.5, fill 8 L; end 1 bar just dropped, 2 L ± 0.5.
      // Burned 8 + 0.5 − 2 = 6.5 L: 300 ÷ 6.5 = 46.2 km/L, ±11%: Good.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 30000, bars: 0, amount: 800, justDropped: false)
        ..barsAnchor('a2', odo: 30300, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, glamour).chains.first;
      expect(chain.startReading.litres, 0.5);
      expect(chain.startReading.uncertaintyLitres, 0.5);
      expect(chain.litres, closeTo(6.5, 1e-9));
      expect(chain.kmpl, closeTo(46.15, 0.01));
      expect(chain.band!.low, closeTo(41.63, 0.01));
      expect(chain.band!.high, closeTo(51.79, 0.01));
      expect(chain.spread, closeTo(0.110, 0.001));
      expect(chain.confidence, Confidence.medium);
    });

    test('0 bars (not just dropped) at the end', () {
      // Start 2 L, fill 2 L; end 0.5 L. Burned 3.5 L: 170 ÷ 3.5 = 48.6.
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 30000, bars: 1, amount: 200)
        ..barsAnchor(
          'a2',
          odo: 30170,
          bars: 0,
          amount: 900,
          justDropped: false,
        );
      final chain = analyzeLog(log.entries, glamour).chains.first;
      expect(chain.litres, closeTo(3.5, 1e-9));
      expect(chain.kmpl, closeTo(48.57, 0.01));
      expect(chain.band!.low, closeTo(40.41, 0.01));
      expect(chain.band!.high, closeTo(60.87, 0.01));
      expect(chain.confidence, Confidence.low); // ±21%
    });

    // 12 L and 4 bars: one bar is 3 L, so a plain 0-bar reading is
    // 0.75 L ± 0.75, unlike the just-dropped 1.5 L ± 0.5. (On a Glamour
    // both are ±0.5 L, so it couldn't tell them apart.)
    final fourBars = Bike(
      model: 'Four-bar bike',
      tankLitres: 12,
      gaugeBars: 4,
      expectedKmplMin: 30,
      expectedKmplMax: 80,
    );

    test('a 0-bar habit chain gets the 0.5 L U', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 50000, bars: 0, amount: 900)
        ..barsAnchor('a2', odo: 50450, bars: 0, amount: 900);
      final chain = analyzeLog(log.entries, fourBars).chains.first;
      expect(chain.startReading.litres, 1.5); // ½ bar
      expect(chain.startReading.uncertaintyLitres, 0.5);
      expect(chain.litres, closeTo(9, 1e-9));
      expect(chain.kmpl, closeTo(50, 1e-9));
      expect(chain.uncertaintyLitres, closeTo(math.sqrt2 * 0.5, 1e-9));
      expect(chain.band!.low, closeTo(46.36, 0.01));
      expect(chain.band!.high, closeTo(54.26, 0.01));
      expect(chain.spread, closeTo(0.0791, 0.0001)); // ±7.9%
      expect(chain.confidence, Confidence.high);
    });

    test('the same chain read as plain 0 bars is only Good', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 50000, bars: 0, amount: 900, justDropped: false)
        ..barsAnchor(
          'a2',
          odo: 50450,
          bars: 0,
          amount: 900,
          justDropped: false,
        );
      final chain = analyzeLog(log.entries, fourBars).chains.first;
      expect(chain.startReading.litres, 0.75);
      expect(chain.startReading.uncertaintyLitres, 0.75);
      expect(chain.litres, closeTo(9, 1e-9));
      expect(chain.uncertaintyLitres, closeTo(math.sqrt2 * 0.75, 1e-9));
      expect(chain.band!.low, closeTo(44.73, 0.01));
      expect(chain.band!.high, closeTo(56.68, 0.01));
      expect(chain.confidence, Confidence.medium); // ±12%
    });

    test(
      'plain bars at both ends: the level cancels, U is half a bar each',
      () {
        final log = LogBuilder()
          ..barsAnchor(
            'a1',
            odo: 1000,
            bars: 2,
            amount: 600,
            justDropped: false,
          )
          ..barsAnchor(
            'a2',
            odo: 1300,
            bars: 2,
            amount: 100,
            justDropped: false,
          );
        final chain = analyzeLog(log.entries, glamour).chains.first;
        expect(chain.litres, closeTo(6, 1e-9));
        expect(chain.uncertaintyLitres, closeTo(math.sqrt2 * 1, 1e-9));
      },
    );

    test('ran out of fuel → full: two precise readings', () {
      // Ran out: 0 L ± 0.2. Full: 10 L ± 0.15. Counted: the ran-out fill
      // (read before it), m1 and the full fill (read after it).
      // Burned 9 + 2 + 4 + 0 − 10 = 5 L: 250 ÷ 5 = 50 km/L, ±5%.
      final log = LogBuilder()
        ..ranOutAnchor('r1', odo: 1000, amount: 900)
        ..fill('m1', 200)
        ..fullAnchor('f1', odo: 1250, amount: 400);
      final chain = analyzeLog(log.entries, testBike).chains.first;
      expect(chain.startReading.litres, 0);
      expect(chain.startReading.uncertaintyLitres, 0.2);
      expect(ids(chain.countedFills), ['r1', 'm1', 'f1']);
      expect(chain.litres, closeTo(5, 1e-9));
      expect(chain.kmpl, closeTo(50, 1e-9));
      expect(chain.uncertaintyLitres, closeTo(0.25, 1e-9));
      expect(chain.confidence, Confidence.high);
    });
  });

  test('an anchor is any refuel with an odometer and a gauge reading', () {
    RefuelEntry refuel({int? odo, int? bars, bool full = false}) => RefuelEntry(
      id: 'x',
      date: DateTime(2026),
      odometer: odo,
      amount: 100,
      pricePerLitre: 100,
      gaugeBars: bars,
      isFull: full,
    );
    expect(refuel(odo: 1000, bars: 3).isAnchor, isTrue);
    expect(refuel(odo: 1000, full: true).isAnchor, isTrue);
    expect(refuel(odo: 1000).isAnchor, isFalse);
    expect(refuel(bars: 3).isAnchor, isFalse);
  });

  group('data problems', () {
    test('closing odometer below the start: broken, and reported', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 5000, bars: 1, amount: 100)
        ..barsAnchor('a2', odo: 4990, bars: 1, amount: 100);
      final analysis = analyzeLog(log.entries, testBike);
      expect(analysis.chains[0].status, ChainStatus.broken);
      expect(analysis.chains[0].breakReason, BreakReason.odometerNotIncreasing);
      expect(analysis.chains[0].end?.id, 'a2');
      expect(analysis.chains[1].start.id, 'a2');
      expect(analysis.issues.single.kind, IssueKind.odometerWentBackwards);
      expect(analysis.issues.single.entryId, 'a2');
    });

    test('same odometer at both anchors: broken, no division by zero', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 5000, bars: 1, amount: 100)
        ..barsAnchor('a2', odo: 5000, bars: 1, amount: 100);
      final chain = analyzeLog(log.entries, testBike).chains[0];
      expect(chain.status, ChainStatus.broken);
      expect(chain.breakReason, BreakReason.odometerNotIncreasing);
      expect(chain.kmpl, isNull);
    });

    test('no fuel burned (₹0 reading-only anchors): broken', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 0)
        ..barsAnchor('a2', odo: 1100, bars: 1, amount: 0);
      final chain = analyzeLog(log.entries, testBike).chains[0];
      expect(chain.status, ChainStatus.broken);
      expect(chain.breakReason, BreakReason.noFuelBurned);
    });

    test('a gauge that rose more than the fuel added: broken, no result', () {
      // 1 bar (1.67 L) + 0.5 L added, then 3 plain bars (4.17 L).
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 50)
        ..barsAnchor('a2', odo: 1050, bars: 3, amount: 100, justDropped: false);
      final chain = analyzeLog(log.entries, testBike).chains[0];
      expect(chain.litres, lessThan(0));
      expect(chain.status, ChainStatus.broken);
      expect(chain.breakReason, BreakReason.noFuelBurned);
      expect(chain.kmpl, isNull);
    });

    test('refuels before the first anchor are unchained', () {
      final log = LogBuilder()
        ..fill('m1', 100)
        ..fill('m2', 200)
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100);
      final analysis = analyzeLog(log.entries, testBike);
      expect(ids(analysis.unchained), ['m1', 'm2']);
      expect(analysis.chains.single.start.id, 'a1');
    });

    test(
      'dates out of order, too many bars, or an impossible fill are reported',
      () {
        final log = <LogEntry>[
          RefuelEntry(
            id: 'x1',
            date: DateTime(2026, 5, 10),
            amount: 100,
            pricePerLitre: 100,
          ),
          RefuelEntry(
            id: 'x2',
            date: DateTime(2026, 5, 8),
            amount: 100,
            pricePerLitre: 100,
            gaugeBars: 7,
          ),
          RefuelEntry(
            id: 'x3',
            date: DateTime(2026, 5, 11),
            amount: 1100, // 11 L into a 10 L tank
            pricePerLitre: 100,
          ),
        ];
        final issues = analyzeLog(log, testBike).issues;
        expect(
          [for (final i in issues) '${i.kind.name}@${i.entryId}'],
          [
            'dateWentBackwards@x2',
            'gaugeAboveBikeBars@x2',
            'fillExceedsTank@x3',
          ],
        );
      },
    );

    test('invalid entries are rejected when created', () {
      final date = DateTime(2026, 1, 1);
      // "Just dropped" without bars.
      expect(
        () => RefuelEntry(
          id: 'x',
          date: date,
          amount: 100,
          pricePerLitre: 100,
          isFull: true,
          justDropped: true,
        ),
        throwsArgumentError,
      );
      // Ran out and Full at once.
      expect(
        () => RefuelEntry(
          id: 'x',
          date: date,
          amount: 100,
          pricePerLitre: 100,
          isFull: true,
          ranOut: true,
        ),
        throwsArgumentError,
      );
      // Bars and Full at once.
      expect(
        () => RefuelEntry(
          id: 'x',
          date: date,
          amount: 100,
          pricePerLitre: 100,
          gaugeBars: 2,
          isFull: true,
        ),
        throwsArgumentError,
      );
      expect(
        () => RefuelEntry(id: 'x', date: date, amount: 100, pricePerLitre: 0),
        throwsArgumentError,
      );
      expect(
        () => RefuelEntry(id: 'x', date: date, amount: -1, pricePerLitre: 100),
        throwsArgumentError,
      );
      expect(
        () => Bike(
          model: 'x',
          tankLitres: 10,
          gaugeBars: 5,
          expectedKmplMin: 60,
          expectedKmplMax: 40,
        ),
        throwsArgumentError,
      );
    });
  });
}
