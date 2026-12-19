import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  /// Full-tank anchors: two results of 10 L each, 42 then 46 km/L.
  LogBuilder twoFullResults() => LogBuilder()
    ..fullAnchor('a', odo: 1000, amount: 500)
    ..fullAnchor('c', odo: 1420, amount: 1000)
    ..fullAnchor('e', odo: 1880, amount: 1000);

  test('nothing to share before the first result', () {
    final b = LogBuilder()..barsAnchor('a', odo: 1000, bars: 2, amount: 200);
    expect(
      communityRecord(
        name: 'Ravi',
        model: 'Test bike',
        listed: true,
        analysis: analyzeLog(b.entries, testBike),
        log: b.entries,
      ),
      isNull,
    );
  });

  test('a record: the chosen name, the model, the estimate and each result '
      'by month, never amounts or readings', () {
    final b = twoFullResults();
    final analysis = analyzeLog(b.entries, testBike);
    final record = communityRecord(
      name: 'Ravi',
      model: 'Hero Glamour',
      listed: true,
      analysis: analysis,
      log: b.entries,
    )!;
    expect(record.kmpl, closeTo(880 / 20, 1e-9));
    expect(record.litres, 20);
    expect(record.ranks, isTrue);
    expect(record.refuels, 3);
    expect(record.results.map((r) => r.kmpl), [42, 46]);
    expect(record.results.first.month, '2026-01');

    final json = record.toJson();
    expect(json.keys, {
      'name',
      'model',
      'listed',
      'kmpl',
      'low',
      'high',
      'litres',
      'ranks',
      'refuels',
      'results',
    });
    expect(json['name'], 'Ravi');
    expect(json['kmpl'], 44.0);
    final result = (json['results']! as List).first as Map;
    expect(result.keys, {'month', 'kmpl', 'low', 'high', 'litres', 'grade'});
  });

  test('only listed bikes measured at Good accuracy or better rank', () {
    final b = twoFullResults();
    final analysis = analyzeLog(b.entries, testBike);
    CommunityRecord record({required bool listed}) => communityRecord(
      name: 'Ravi',
      model: 'My own bike',
      listed: listed,
      analysis: analysis,
      log: b.entries,
    )!;
    expect(record(listed: false).ranks, isFalse);

    // 2 L measured: Rough accuracy, shared but not ranked.
    final rough = LogBuilder()
      ..barsAnchor('a', odo: 1000, bars: 2, amount: 100)
      ..fill('b', 100)
      ..barsAnchor('c', odo: 1100, bars: 2, amount: 100);
    final small = communityRecord(
      name: 'Ravi',
      model: 'Hero Glamour',
      listed: true,
      analysis: analyzeLog(rough.entries, testBike),
      log: rough.entries,
    )!;
    expect(small.litres, closeTo(2, 1e-9));
    expect(small.ranks, isFalse);
  });

  test('models rank by average km/L once 3 riders count; the rest wait', () {
    ModelStats stats(String model, int riders, double? kmpl) => ModelStats(
      model: model,
      riders: riders,
      averageLow: kmpl == null ? null : kmpl - 5,
      averageHigh: kmpl == null ? null : kmpl + 5,
      averageKmpl: kmpl,
    );
    final ranking = rankModels([
      stats('Hero Glamour', 14, 48),
      stats('Bajaj Platina 100', 12, 66),
      stats('TVS Radeon', 9, 70), // high, but too few riders (10 needed)
      stats('Honda Shine 125', 0, null),
      stats('Hero HF Deluxe', 10, 61),
    ]);
    expect(rankMinRiders, 10);
    expect(ranking.ranked.map((s) => s.model), [
      'Bajaj Platina 100',
      'Hero HF Deluxe',
      'Hero Glamour',
    ]);
    expect(ranking.waiting.map((s) => s.model), [
      'TVS Radeon',
      'Honda Shine 125',
    ]);
  });
}
