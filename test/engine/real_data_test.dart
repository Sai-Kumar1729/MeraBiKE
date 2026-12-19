import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

/// The owner's Hero Glamour log at ₹116/L. The dates are placeholders.
final realLog = <LogEntry>[
  // 1. 83050 km, 1 bar just dropped, ₹116 (anchor)
  RefuelEntry(
    id: 'r1',
    date: DateTime(2026, 11, 1),
    odometer: 83050,
    amount: 116,
    pricePerLitre: 116,
    gaugeBars: 1,
    justDropped: true,
  ),
  // 2. no odometer, ₹416
  RefuelEntry(
    id: 'r2',
    date: DateTime(2026, 11, 3),
    amount: 416,
    pricePerLitre: 116,
  ),
  // 3. no odometer, ₹400
  RefuelEntry(
    id: 'r3',
    date: DateTime(2026, 11, 6),
    amount: 400,
    pricePerLitre: 116,
  ),
  // 4. 83308 km, 1 bar just dropped, ₹116 (anchor)
  RefuelEntry(
    id: 'r4',
    date: DateTime(2026, 11, 9),
    odometer: 83308,
    amount: 116,
    pricePerLitre: 116,
    gaugeBars: 1,
    justDropped: true,
  ),
  // 5. 83336 km, gauge unknown, ₹160: not an anchor (no gauge reading)
  RefuelEntry(
    id: 'r5',
    date: DateTime(2026, 11, 10),
    odometer: 83336,
    amount: 160,
    pricePerLitre: 116,
  ),
];

Bike glamour({required double minKmpl, required double maxKmpl}) => Bike(
  model: 'Hero Glamour',
  tankLitres: 10,
  gaugeBars: 5,
  expectedKmplMin: minKmpl,
  expectedKmplMax: maxKmpl,
);

void main() {
  // A fence wide enough to hold this bike's measured ~32 km/L. The last test
  // shows what a typical Glamour fence does with the same data.
  final analysis = analyzeLog(realLog, glamour(minKmpl: 25, maxKmpl: 70));

  test(
    'entry 4 closes chain 1: 258 km, 8.03 L, about 32.1 km/L, Very good',
    () {
      expect(analysis.chains, hasLength(2));
      final chain = analysis.chains[0];
      expect(chain.status, ChainStatus.closed);
      // Both ends at 1 bar just dropped: 2 L each, so the level change is 0.
      expect(chain.startReading.litres, 2);
      expect(chain.endReading!.litres, 2);
      expect(chain.start.id, 'r1');
      expect(chain.end?.id, 'r4');
      expect(chain.distanceKm, 258);
      // Pre-fill anchors: r1's fill counts, r4's fill starts chain 2.
      expect([for (final r in chain.countedFills) r.id], ['r1', 'r2', 'r3']);
      expect(chain.litres, closeTo(8.03, 0.01)); // ₹932 / ₹116
      expect(chain.kmpl, closeTo(32.1, 0.05));
      // Two readings at ±0.5 L each: U = √(0.5² + 0.5²) = 0.71 L.
      expect(chain.uncertaintyLitres, closeTo(0.707, 0.001));
      expect(chain.band!.low, closeTo(29.51, 0.01)); // 258 / (8.03 + 0.71)
      expect(chain.band!.high, closeTo(35.21, 0.01)); // 258 / (8.03 - 0.71)
      // A habit chain keeps its label: ±8.9% is Very good, as 8.03 L was.
      expect(chain.spread, closeTo(0.0887, 0.0005));
      expect(chain.confidence, Confidence.high);
      expect(chain.plausibility, Plausibility.inRange);
    },
  );

  test('entry 5 leaves chain 2 open with 2.38 L logged', () {
    final chain = analysis.chains[1];
    expect(chain.status, ChainStatus.open);
    expect(chain.start.id, 'r4');
    expect(chain.end, isNull);
    expect([for (final r in chain.countedFills) r.id], ['r4', 'r5']);
    expect(chain.litres, closeTo(2.38, 0.01)); // (₹116 + ₹160) / ₹116
    expect(chain.distanceKm, 28); // so far: 83336 − 83308
    expect(chain.kmpl, isNull);
    expect(chain.band, isNull);
    expect(analysis.openChain, same(chain));
  });

  test('the current estimate is chain 1 alone', () {
    final current = analysis.current!;
    expect(current.chains, hasLength(1));
    expect(current.kmpl, closeTo(32.1, 0.05));
    expect(current.band.low, closeTo(29.51, 0.01));
    expect(current.band.high, closeTo(35.21, 0.01));
    expect(current.confidence, Confidence.high);
    expect(analysis.issues, isEmpty);
    expect(analysis.unchained, isEmpty);
  });

  test('a typical Glamour fence (40–65 km/L) flags chain 1 as below range', () {
    // The whole range, 29.5–35.2, is below 40.
    final flagged = analyzeLog(realLog, glamour(minKmpl: 40, maxKmpl: 65));
    expect(flagged.chains[0].status, ChainStatus.flagged);
    expect(flagged.chains[0].plausibility, Plausibility.belowRange);
    expect(flagged.current, isNull, reason: 'flagged chains wait for the user');
  });

  test('if entry 5 had a gauge reading, it would close chain 2', () {
    // Say the gauge showed 2 bars (not just dropped): (2 − ½) × 2 = 3 L.
    // Chain 2 counts entry 4's ₹116 (1 L), started at 2 L:
    // burned 1 + 2 − 3 = 0 L, so it ends with no result.
    final withGauge = [
      ...realLog.take(4),
      RefuelEntry(
        id: 'r5',
        date: DateTime(2026, 11, 10),
        odometer: 83336,
        amount: 160,
        pricePerLitre: 116,
        gaugeBars: 2,
      ),
    ];
    final again = analyzeLog(withGauge, glamour(minKmpl: 25, maxKmpl: 70));
    expect(again.chains, hasLength(3));
    expect(again.chains[1].end?.id, 'r5');
    expect(again.chains[1].litres, closeTo(0, 1e-9));
    expect(again.chains[1].breakReason, BreakReason.noFuelBurned);
    expect(again.current!.kmpl, closeTo(32.1, 0.05), reason: 'unchanged');

    // At 1 bar (not just dropped), 1 L: burned 1 + 2 − 1 = 2 L over 28 km.
    final oneBar = [
      ...realLog.take(4),
      RefuelEntry(
        id: 'r5',
        date: DateTime(2026, 11, 10),
        odometer: 83336,
        amount: 160,
        pricePerLitre: 116,
        gaugeBars: 1,
      ),
    ];
    final chain = analyzeLog(
      oneBar,
      glamour(minKmpl: 25, maxKmpl: 70),
    ).chains[1];
    expect(chain.litres, closeTo(2, 1e-9));
    expect(chain.kmpl, closeTo(14, 1e-9));
    // ±√(0.5² + 1²) = 1.12 L on 2 L: the range is too wide to call it
    // unusual, and it is Rough.
    expect(chain.band!.low, closeTo(28 / (2 + 1.118), 0.01));
    expect(chain.confidence, Confidence.low);
  });
}
