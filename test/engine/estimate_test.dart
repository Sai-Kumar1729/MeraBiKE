import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  // Three back-to-back 1-bar chains: 225 km/5 L (45), 330 km/6 L (55),
  // 225 km/5 L (45).
  LogBuilder threeChains() => LogBuilder()
    ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
    ..fill('m1', 400)
    ..barsAnchor('a2', odo: 1225, bars: 1, amount: 100)
    ..fill('m2', 500)
    ..barsAnchor('a3', odo: 1555, bars: 1, amount: 100)
    ..fill('m3', 400)
    ..barsAnchor('a4', odo: 1780, bars: 1, amount: 100);

  group('overall estimate', () {
    test('is the litres-weighted average of accepted chains', () {
      final log = LogBuilder()
        ..barsAnchor('a1', odo: 1000, bars: 1, amount: 100)
        ..fill('m1', 400)
        ..barsAnchor('a2', odo: 1225, bars: 1, amount: 100)
        ..fill('m2', 500)
        ..barsAnchor('a3', odo: 1555, bars: 1, amount: 100);
      final current = analyzeLog(log.entries, testBike).current!;

      const weighted = (45 * 5 + 55 * 6) / (5 + 6);
      expect(current.chains, hasLength(2));
      expect(current.kmpl, closeTo(weighted, 1e-9));
      expect(current.kmpl, closeTo(555 / 11, 1e-9));
      expect(current.confidence, Confidence.high); // ±6.5%
    });

    test('back-to-back chains share anchors: only the two outer readings '
        'count', () {
      final current = analyzeLog(threeChains().entries, testBike).current!;
      const u = math.sqrt2 * 0.5;
      expect(current.uncertaintyLitres, closeTo(u, 1e-9));
      expect(current.band.low, closeTo(780 / (16 + u), 1e-9));
      expect(current.band.high, closeTo(780 / (16 - u), 1e-9));
    });

    test('a gap between accepted chains adds a second U, in quadrature', () {
      final current = analyzeLog(
        threeChains().entries,
        testBike,
        decisions: const [
          ChainDecision(
            startEntryId: 'a2',
            endEntryId: 'a3',
            kind: ChainDecisionKind.discard,
          ),
        ],
      ).current!;
      expect(current.chains.map((c) => c.id), ['a1', 'a3']);
      expect(current.kmpl, closeTo(45, 1e-9));
      // Two independent runs, each √2 × 0.5: √(0.5 + 0.5) = 1 L.
      expect(current.uncertaintyLitres, closeTo(1, 1e-9));
    });
  });

  test('mixed levels back to back: the middle levels and their errors '
      'cancel', () {
    // a1 1 bar (just dropped) → b 3 plain bars → a3 1 bar (just dropped).
    // On their own both chains carry the 3-bar reading's ±0.83 L; together
    // only the two outer ±0.5 L readings are left.
    final log = LogBuilder()
      ..barsAnchor('a1', odo: 1000, bars: 1, amount: 700)
      ..barsAnchor('b', odo: 1250, bars: 3, amount: 200, justDropped: false)
      ..fill('m1', 300)
      ..barsAnchor('a3', odo: 1625, bars: 1, amount: 100);
    final analysis = analyzeLog(log.entries, testBike);
    final first = analysis.chains[0];
    final second = analysis.chains[1];
    const bar = 10 / 6;
    final u = math.sqrt(0.25 + (bar / 2) * (bar / 2));
    expect(first.uncertaintyLitres, closeTo(u, 1e-9));
    expect(second.uncertaintyLitres, closeTo(u, 1e-9));
    expect(first.litres, closeTo(7 + bar - 2.5 * bar, 1e-9));
    expect(second.litres, closeTo(5 + 2.5 * bar - bar, 1e-9));

    final current = analysis.current!;
    expect(current.litres, closeTo(12, 1e-9), reason: 'all fuel added');
    expect(current.kmpl, closeTo(625 / 12, 1e-9));
    expect(current.uncertaintyLitres, closeTo(math.sqrt2 * 0.5, 1e-9));
  });

  group('accuracy (owner, Dec 2026)', () {
    test('half the range ÷ the estimate: ≤10% Very good, ≤20% Good', () {
      expect(Confidence.forSpread(0.10), Confidence.high);
      expect(Confidence.forSpread(0.1001), Confidence.medium);
      expect(Confidence.forSpread(0.20), Confidence.medium);
      expect(Confidence.forSpread(0.2001), Confidence.low);
      expect(Confidence.forSpread(null), Confidence.low);
    });

    test('the spread matches the range it describes', () {
      final band = KmplBand.from(
        distanceKm: 258,
        litres: 8.03,
        uncertaintyLitres: 0.707,
      );
      final halfWidth = (band.high! - band.low) / 2;
      expect(
        relativeSpread(8.03, 0.707),
        closeTo(halfWidth / (258 / 8.03), 1e-9),
      );
    });

    test(
      'a habit chain (±0.71 L): Good from 3.67 L, Very good from 7.14 L',
      () {
        const u = math.sqrt2 * 0.5;
        expect(litresForSpread(0.20, u), closeTo(3.67, 0.01));
        expect(litresForSpread(0.10, u), closeTo(7.14, 0.01));
      },
    );
  });

  test('band has no upper bound when litres <= U', () {
    final band = KmplBand.from(
      distanceKm: 20,
      litres: 0.4,
      uncertaintyLitres: 0.5,
    );
    expect(band.low, closeTo(20 / 0.9, 1e-9));
    expect(band.high, isNull);
  });
}
