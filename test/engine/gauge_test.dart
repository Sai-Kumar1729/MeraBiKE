import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

/// The TVS Radeon (digital) as its 2026 manual describes the gauge: five
/// bars, dropping to 0 at about 1.9 L, 1 at 3 L, 3 at 5 L and 4 at 8 L (2 is
/// taken halfway, 4 L), in a 10 L tank.
final radeon = Bike(
  model: 'TVS Radeon',
  tankLitres: 10,
  gaugeBars: 5,
  expectedKmplMin: 40,
  expectedKmplMax: 80,
  gaugeLevels: const [1.9, 3, 4, 5, 8],
);

RefuelEntry reading({
  int? bars,
  bool justDropped = false,
  bool full = false,
  bool ranOut = false,
}) => RefuelEntry(
  id: 'r',
  date: DateTime(2026, 1, 1),
  odometer: 1000,
  amount: 100,
  pricePerLitre: 100,
  gaugeBars: bars,
  justDropped: justDropped,
  isFull: full,
  ranOut: ranOut,
);

void main() {
  group('a gauge whose bars the maker places (idea F)', () {
    (double, double) level(RefuelEntry r) {
      final reading = TankReading.of(r, radeon)!;
      return (reading.litres, reading.uncertaintyLitres);
    }

    test('just dropped: the maker\'s level, ± the usual 0.5 L', () {
      expect(level(reading(bars: 1, justDropped: true)), (3.0, 0.5));
      expect(level(reading(bars: 0, justDropped: true)), (1.9, 0.5));
      expect(level(reading(bars: 4, justDropped: true)), (8.0, 0.5));
    });

    test('any other time: the middle of the span the bars show for, ± half '
        'of it', () {
      // 3 bars show from 4 L (when it drops to 2) up to 5 L.
      expect(level(reading(bars: 3)), (4.5, 0.5));
      // 4 bars: 5–8 L, a long bar.
      expect(level(reading(bars: 4)), (6.5, 1.5));
      // All 5: 8 L to the full 10 L.
      expect(level(reading(bars: 5)), (9.0, 1.0));
      // 0 bars: anywhere from empty to 1.9 L.
      final empty = level(reading(bars: 0));
      expect(empty.$1, closeTo(0.95, 1e-9));
      expect(empty.$2, closeTo(0.95, 1e-9));
    });

    test('Full and Ran out are the same as without the maker\'s levels', () {
      expect(level(reading(full: true)), (10.0, 0.15));
      expect(level(reading(ranOut: true)), (0.0, 0.2));
    });

    test('a measurement from 1 bar (just dropped) to 3 bars, checked by '
        'hand: the maker\'s levels give 54.5 km/L, even bars 75', () {
      final log = LogBuilder(price: 100)
        // 1 bar just dropped: 3 L in the tank, plus 3 L filled (counted).
        ..barsAnchor('a', odo: 1000, bars: 1, amount: 300)
        ..fill('b', 400) // 4 L top-up
        // 3 bars, not just dropped: 4.5 ± 0.5 L. Its fill starts the next.
        ..barsAnchor('c', odo: 1300, bars: 3, amount: 200, justDropped: false);

      final chain = analyzeLog(log.entries, radeon).chains.first;
      // Burned = 3 + 4 added + 3 at the start − 4.5 at the end = 5.5 L.
      expect(chain.litres, closeTo(5.5, 1e-9));
      expect(chain.kmpl, closeTo(300 / 5.5, 1e-9)); // 54.5
      // U = √(0.5² + 0.5²).
      expect(chain.uncertaintyLitres, closeTo(0.7071, 1e-4));
      expect(chain.band!.low, closeTo(48.33, 0.01));
      expect(chain.band!.high, closeTo(62.59, 0.01));
      expect(chain.confidence, Confidence.medium);

      // The owner's even bars (2 L each): 2 L at the start, 5 ± 1 L at the
      // end, so 3 + 4 + 2 − 5 = 4 L burned: 75 km/L, a third too high.
      final even = analyzeLog(
        log.entries,
        radeon.withGaugeLevels(null),
      ).chains.first;
      expect(even.litres, closeTo(4, 1e-9));
      expect(even.kmpl, closeTo(75, 1e-9));
    });

    test('a habit measurement (1 bar to 1 bar) gives the same result either '
        'way: the levels cancel', () {
      final log = LogBuilder(price: 100)
        ..barsAnchor('a', odo: 1000, bars: 1, amount: 500)
        ..fill('b', 200)
        ..barsAnchor('c', odo: 1350, bars: 1, amount: 300);
      final maker = analyzeLog(log.entries, radeon).chains.first;
      final even = analyzeLog(
        log.entries,
        radeon.withGaugeLevels(null),
      ).chains.first;
      expect(maker.litres, closeTo(7, 1e-9));
      expect(maker.kmpl, closeTo(50, 1e-9));
      expect(maker.band!.low, closeTo(even.band!.low, 1e-9));
      expect(maker.band!.high, closeTo(even.band!.high!, 1e-9));
    });

    test('levels must be one per bar, rising, inside the tank', () {
      Bike bike(List<double> levels) => Bike(
        model: 'x',
        tankLitres: 10,
        gaugeBars: 3,
        expectedKmplMin: 40,
        expectedKmplMax: 70,
        gaugeLevels: levels,
      );
      expect(() => bike([1, 3, 6]), returnsNormally);
      expect(() => bike([1, 3]), throwsArgumentError);
      expect(() => bike([3, 1, 6]), throwsArgumentError);
      expect(() => bike([0, 3, 6]), throwsArgumentError);
      expect(() => bike([1, 3, 10]), throwsArgumentError);
    });
  });

  group('the catalog gives the maker\'s levels', () {
    final catalog = parseBikeCatalog(
      File('assets/bikes.json').readAsStringSync(),
    );
    BikeModel named(String name) => catalog.firstWhere((m) => m.model == name);

    test('the TVS manuals\' levels are listed; models whose manual wasn\'t '
        'read have none', () {
      expect(named('TVS Radeon').gaugeLevels, [1.9, 3, 4, 5, 8]);
      expect(named('TVS Star City Plus').gaugeLevels, [
        1.25,
        2.5,
        3.5,
        4.5,
        5.5,
        7.5,
      ]);
      expect(named('Hero Glamour').gaugeLevels, isNull);
    });

    test('they apply only while the rider keeps the maker\'s tank and bar '
        'count', () {
      final model = named('TVS Radeon');
      expect(model.toBike().gaugeLevels, model.gaugeLevels);
      expect(model.toBike(gaugeBars: 4).gaugeLevels, isNull);
      expect(model.toBike(tankLitres: 9).gaugeLevels, isNull);

      final stored = model.toBike().withGaugeLevels(null);
      expect(withCatalogModel(stored, catalog).gaugeLevels, model.gaugeLevels);
      expect(
        withCatalogModel(model.toBike(gaugeBars: 6), catalog).gaugeLevels,
        isNull,
      );
      expect(withCatalogModel(testBike, catalog).gaugeLevels, isNull);
    });

    test('a broken gaugeLevels entry is a format error', () {
      String catalogWith(String levels) =>
          '{"models": [{"model": "X", "tankLitres": 10, "gaugeBars": 3, '
          '"expectedKmplMin": 40, "expectedKmplMax": 70, "verified": false, '
          '"gaugeLevels": $levels}]}';
      expect(parseBikeCatalog(catalogWith('[1, 3, 6]')), hasLength(1));
      for (final bad in ['[1, 3]', '[3, 1, 6]', '[1, 3, 12]', '"low"']) {
        expect(
          () => parseBikeCatalog(catalogWith(bad)),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });
}
