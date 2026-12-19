import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  group('checkpoints', () {
    const oneBar = AnchorLevel.bars(1);
    const full = AnchorLevel.full();

    test('"just dropped" is ticked by default at the rider\'s level only', () {
      expect(isUsualLevel(usual: oneBar, gaugeBars: 1), isTrue);
      expect(isUsualLevel(usual: oneBar, gaugeBars: 2), isFalse);
      expect(isUsualLevel(usual: oneBar, gaugeBars: null), isFalse);
      expect(
        isUsualLevel(usual: const AnchorLevel.bars(0), gaugeBars: 0),
        isTrue,
      );
      expect(isUsualLevel(usual: full, gaugeBars: 1), isFalse);
    });

    test('the level is stored as a short key and read back', () {
      expect(oneBar.key, 'bars:1');
      expect(full.key, 'full');
      expect(AnchorLevel.parse('bars:2'), const AnchorLevel.bars(2));
      expect(AnchorLevel.parse('full'), full);
      expect(AnchorLevel.parse('nonsense'), isNull);
      expect(AnchorLevel.parse(null), isNull);
    });

    final open1Bar = analyzeLog(
      (LogBuilder()..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)).entries,
      testBike,
    ).openChain;

    test('what an odometer + gauge refuel does: starts or completes a '
        'measurement', () {
      expect(anchorEffect(null, isAnchor: true), AnchorEffect.startsChain);
      expect(anchorEffect(open1Bar, isAnchor: true), AnchorEffect.closesChain);
      expect(anchorEffect(open1Bar, isAnchor: false), AnchorEffect.notPossible);
    });
  });

  group('missed refuel placement', () {
    // Dates: a1 2 Jan, m1 3 Jan, a2 4 Jan, m2 5 Jan.
    final log =
        (LogBuilder()
              ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
              ..fill('m1', 300)
              ..barsAnchor('a2', odo: 1200, bars: 1, amount: 100)
              ..fill('m2', 200))
            .entries;
    final chains = analyzeLog(log, testBike).chains;
    final closed = chains[0];
    final open = chains[1];

    test('goes after the chain entries on or before its date', () {
      expect(missedRefuelIndex(log, closed, DateTime(2026, 1, 3, 18)), 2);
    });

    test('never after the closing anchor, even on a later date', () {
      expect(missedRefuelIndex(log, closed, DateTime(2026, 1, 9)), 2);
    });

    test('never before the start anchor', () {
      expect(missedRefuelIndex(log, closed, DateTime(2025, 12, 1)), 1);
    });

    test('in the open chain it goes in date order', () {
      expect(missedRefuelIndex(log, open, DateTime(2026, 1, 4)), 3);
      expect(missedRefuelIndex(log, open, DateTime(2026, 1, 9)), 4);
    });

    test('the default chain is the last one started on or before the date', () {
      expect(chainForDate(chains, DateTime(2026, 1, 3)), same(closed));
      expect(chainForDate(chains, DateTime(2026, 1, 4)), same(open));
      expect(chainForDate(chains, DateTime(2025, 12, 1)), isNull);
    });

    test('inserting it there adds its litres to that chain', () {
      final withMissed = [...log]
        ..insert(
          missedRefuelIndex(log, closed, DateTime(2026, 1, 3)),
          RefuelEntry(
            id: 'missed',
            date: DateTime(2026, 1, 3),
            amount: 100,
            pricePerLitre: 100,
          ),
        );
      final chain = analyzeLog(withMissed, testBike).chains.first;
      expect(chain.countedFills.map((r) => r.id), ['a1', 'm1', 'missed']);
    });
  });

  group('km left (approximate)', () {
    final log =
        (LogBuilder(price: 116)
              ..barsAnchor('r1', odo: 83050, bars: 1, amount: 116)
              ..fill('r2', 416)
              ..fill('r3', 400)
              ..barsAnchor('r4', odo: 83308, bars: 1, amount: 116)
              ..fill('r5', 160, odo: 83336))
            .entries;
    final glamour = Bike(
      model: 'Hero Glamour',
      tankLitres: 10,
      gaugeBars: 5,
      expectedKmplMin: 25,
      expectedKmplMax: 70,
    );

    test('anchor fuel + fills since − fuel used, at the current km/L', () {
      final analysis = analyzeLog(log, glamour);
      final estimate = estimateKmLeft(analysis, glamour)!;
      final kmpl = analysis.current!.kmpl;
      const atAnchor = 1 * 10 / 5; // 1 bar of a 5-bar, 10 L gauge
      final fuel = atAnchor + (116 + 160) / 116 - 28 / kmpl;
      expect(estimate.litresAtAnchor, atAnchor);
      expect(estimate.fuelLitres, closeTo(fuel, 1e-9));
      expect(estimate.kmLeft, closeTo(fuel * kmpl, 1e-9));
      expect(estimate.kmLeft, closeTo(112.6, 0.1));
      expect(estimate.kmplIsModelGuess, isFalse);
      expect(estimate.asOfOdometer, 83336);
    });

    test('before any result it uses the middle of the expected range', () {
      final analysis = analyzeLog(log.sublist(3), glamour);
      final estimate = estimateKmLeft(analysis, glamour)!;
      expect(estimate.kmplUsed, 47.5);
      expect(estimate.kmplIsModelGuess, isTrue);
    });

    test('no open chain: no estimate', () {
      final analysis = analyzeLog(log.sublist(0, 3), glamour);
      expect(analysis.openChain, isNotNull);
      final none = analyzeLog(const [], glamour);
      expect(estimateKmLeft(none, glamour), isNull);
    });
  });

  group('the next-step tip (idea C)', () {
    const oneBar = AnchorLevel.bars(1);
    LogAnalysis openWith(double litres) => analyzeLog(
      (LogBuilder()
            ..barsAnchor('a', odo: 1000, bars: 1, amount: litres * 100)
            ..fill('b', 0))
          .entries,
      testBike,
    );

    test('suggests a full tank only when it lifts the accuracy a step', () {
      // 3 L so far: Rough at the usual 1 bar (±25%), Good if filled full
      // (±18%).
      expect(nextStepFor(openWith(3), testBike, oneBar), NextStep.fillToFull);
      // 5 L: Good either way (±14% / ±10.6%): no tip.
      expect(nextStepFor(openWith(5), testBike, oneBar), isNull);
      // 6 L: Good at 1 bar (±12%), Very good full (±8.8%).
      expect(nextStepFor(openWith(6), testBike, oneBar), NextStep.fillToFull);
      // 9 L: Very good already.
      expect(nextStepFor(openWith(9), testBike, oneBar), isNull);
    });

    test(
      'never for a rider who fills to the top, or with nothing measuring',
      () {
        expect(
          nextStepFor(openWith(3), testBike, const AnchorLevel.full()),
          isNull,
        );
        expect(
          nextStepFor(analyzeLog(const [], testBike), testBike, oneBar),
          isNull,
        );
      },
    );
  });
}
