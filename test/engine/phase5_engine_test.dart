import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  /// Two back-to-back 2-bar results (50 and 62.5 km/L), then an open chain.
  /// Entries fall on 2 to 9 January 2026.
  LogBuilder twoResults() => LogBuilder()
    ..barsAnchor('a', odo: 1000, bars: 2, amount: 200)
    ..fill('b', 200)
    ..barsAnchor('c', odo: 1200, bars: 2, amount: 100) // 200 km / 4 L
    ..fill('d', 300)
    ..barsAnchor('e', odo: 1450, bars: 2, amount: 100) // 250 km / 4 L
    ..fill('f', 100)
    ..fill('g', 100)
    ..fill('h', 100);

  group('milestones', () {
    test('earned from the log, with dates; the rest show progress', () {
      final b = twoResults();
      final analysis = analyzeLog(b.entries, testBike);
      final all = milestones(
        log: b.entries,
        analysis: analysis,
        care: const [],
        today: DateTime(2026, 1, 20),
      );
      Milestone of(MilestoneKind k) => all.firstWhere((m) => m.kind == k);

      expect(of(MilestoneKind.firstRefuel).achievedOn, DateTime(2026, 1, 2));
      expect(
        of(MilestoneKind.firstCheckpoint).achievedOn,
        DateTime(2026, 1, 2),
      );
      expect(of(MilestoneKind.firstResult).achievedOn, DateTime(2026, 1, 4));
      expect(of(MilestoneKind.fiveRefuels).achievedOn, DateTime(2026, 1, 6));
      // 4 L, then 4 L more back to back: ±0.71 L on 8 L is ±8.9%, so the
      // second result makes it Very good.
      expect(
        of(MilestoneKind.veryGoodAccuracy).achievedOn,
        DateTime(2026, 1, 6),
      );
      expect(of(MilestoneKind.thousandKm).progress, closeTo(0.45, 1e-9));
      expect(of(MilestoneKind.firstCare).achieved, isFalse);
      expect(of(MilestoneKind.twentyFiveRefuels).progress, 8 / 25);
      // January isn't over on the 20th.
      expect(of(MilestoneKind.firstMonth).achieved, isFalse);
      expect(of(MilestoneKind.sixMonths).achieved, isFalse);
    });

    test('a month ends, a care record counts, and six months pass', () {
      final b = twoResults();
      final all = milestones(
        log: b.entries,
        analysis: analyzeLog(b.entries, testBike),
        care: [
          CareRecord(
            id: '1',
            item: CareItem.chainLube,
            date: DateTime(2026, 1, 15),
          ),
        ],
        today: DateTime(2026, 7, 2),
      );
      Milestone of(MilestoneKind k) => all.firstWhere((m) => m.kind == k);
      expect(of(MilestoneKind.firstMonth).achievedOn, DateTime(2026, 2));
      expect(of(MilestoneKind.firstCare).achievedOn, DateTime(2026, 1, 15));
      expect(of(MilestoneKind.sixMonths).achievedOn, DateTime(2026, 7, 2));
    });

    test('an empty log has earned nothing', () {
      final all = milestones(
        log: const [],
        analysis: analyzeLog(const [], testBike),
        care: const [],
        today: DateTime(2026, 1, 1),
      );
      expect(all.where((m) => m.achieved), isEmpty);
      expect(all, hasLength(MilestoneKind.values.length));
    });
  });

  group('month report', () {
    test('spend, litres, km between readings and the results that ended', () {
      final b = twoResults();
      final analysis = analyzeLog(b.entries, testBike);
      final report = monthReport(b.entries, analysis, 2026, 1)!;
      expect(report.rupees, 1200);
      expect(report.litres, 12);
      expect(report.fills, 8);
      expect(report.averagePrice, 100);
      expect(report.kmBetweenReadings, 450);
      expect(report.results.map((c) => c.kmpl), [50, 62.5]);
      expect(report.bestResult!.kmpl, 62.5);
      expect(report.previous, isNull);
      expect(monthReport(b.entries, analysis, 2026, 2), isNull);
    });
  });

  group('money', () {
    test('average price paid is litres-weighted', () {
      final log = [
        RefuelEntry(
          id: '1',
          date: DateTime(2026, 1, 1),
          amount: 100,
          pricePerLitre: 100,
        ),
        RefuelEntry(
          id: '2',
          date: DateTime(2026, 1, 2),
          amount: 220,
          pricePerLitre: 110,
        ),
      ];
      // ₹320 for 3 L.
      expect(
        averagePricePaid(log, DateTime(2026, 1, 2)),
        closeTo(106.67, 0.01),
      );
      expect(averagePricePaid(log, DateTime(2026, 6, 1)), isNull);
    });

    test(
      'the what-if uses the rider\'s own best, only when clearly better',
      () {
        // Full-tank anchors keep the ranges narrow: 42 then 59 km/L. Such a
        // jump is Unusual against the rider's own mileage, so the rider has
        // confirmed it.
        final b = LogBuilder()
          ..fullAnchor('a', odo: 1000, amount: 500)
          ..fullAnchor('c', odo: 1420, amount: 1000) // 420 km / 10 L
          ..fullAnchor('e', odo: 2010, amount: 1000); // 590 km / 10 L
        final analysis = analyzeLog(
          b.entries,
          testBike,
          decisions: const [
            ChainDecision(
              startEntryId: 'c',
              endEntryId: 'e',
              kind: ChainDecisionKind.accept,
            ),
          ],
        );
        final current = analysis.current!;
        final whatIf = bestResultWhatIf(
          analysis: analysis,
          current: current,
          spend: 1000,
        )!;
        expect(whatIf.best.kmpl, 59);
        // The least saving: current range's top against the best's bottom.
        expect(
          whatIf.atLeast,
          closeTo(
            1000 * (1 - current.band.high! / whatIf.best.band!.low),
            1e-9,
          ),
        );
        expect(whatIf.atLeast, greaterThan(100));
        // Nothing spent: nothing to say.
        expect(
          bestResultWhatIf(analysis: analysis, current: current, spend: 0),
          isNull,
        );

        // Ranges that overlap make no claim.
        final close = analyzeLog(twoResults().entries, testBike);
        expect(
          bestResultWhatIf(
            analysis: close,
            current: close.current!,
            spend: 1000,
          ),
          isNull,
        );
      },
    );
  });

  group('discoveries', () {
    test('only facts with enough data behind them', () {
      final b = twoResults();
      final analysis = analyzeLog(b.entries, testBike);
      final found = discoveries(b.entries, analysis, DateTime(2026, 1, 20));

      final best = found.whereType<BestResult>().single;
      expect(best.chain.kmpl, 62.5);
      expect(best.ofCount, 2);
      final distance = found.whereType<DistanceTracked>().single;
      expect(distance.km, 450);
      final month = found.whereType<MonthSoFar>().single;
      expect(month.rupees, 1200);
      expect(month.lastMonthSameDays, isNull);
      // ₹100 four times.
      expect(found.whereType<UsualAmount>().single.rupees, 100);
      // One price throughout.
      expect(found.whereType<PriceMoved>(), isEmpty);
    });

    test('one a day, the same all day', () {
      final all = [
        const UsualAmount(100, 3),
        const UsualAmount(200, 3),
        const UsualAmount(300, 3),
      ];
      final morning = discoveryOfTheDay(all, DateTime(2026, 3, 5, 8));
      final evening = discoveryOfTheDay(all, DateTime(2026, 3, 5, 22));
      final tomorrow = discoveryOfTheDay(all, DateTime(2026, 3, 6, 8));
      expect(morning, same(evening));
      expect(tomorrow, isNot(same(morning)));
      expect(discoveryOfTheDay(const [], DateTime(2026)), isNull);
    });

    test(
      'quick amounts: the rider\'s favourites first, then the usual four',
      () {
        expect(quickAmounts(const []), [100, 200, 300, 500]);
        final b = LogBuilder()
          ..fill('1', 150)
          ..fill('2', 150)
          ..fill('3', 250)
          ..fill('4', 250)
          ..fill('5', 250)
          ..fill('6', 99.5);
        expect(quickAmounts(b.entries), [100, 150, 200, 250]);
      },
    );
  });
}
