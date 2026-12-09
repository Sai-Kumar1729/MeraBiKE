import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import 'helpers.dart';

void main() {
  CareRecord record(
    CareItem item,
    DateTime date, {
    int? odo,
    String id = '1',
  }) => CareRecord(id: id, item: item, date: date, odometer: odo);

  CareStatus statusOf(
    CareItem item,
    List<CareRecord> records, {
    required int? odometer,
    required DateTime today,
    Map<CareItem, CareInterval> intervals = defaultCareIntervals,
  }) => careStatuses(
    records: records,
    intervals: intervals,
    odometer: odometer,
    bike: testBike,
    today: today,
  ).firstWhere((s) => s.item == item);

  test('nothing logged yet: no countdown and nothing due', () {
    final s = statusOf(
      CareItem.engineOil,
      [],
      odometer: 12000,
      today: DateTime(2026, 6, 1),
    );
    expect(s.needsFirstRecord, isTrue);
    expect(s.state, DueState.ok);
    expect(s.used, isNull);
  });

  test('oil counts down by km and days; the nearer one decides', () {
    final oil = record(CareItem.engineOil, DateTime(2026, 1, 1), odo: 10000);
    final s = statusOf(
      CareItem.engineOil,
      [oil],
      odometer: 12000,
      today: DateTime(2026, 2, 1),
    );
    expect(s.kmLeft, 1000);
    expect(s.daysLeft, 180 - 31);
    expect(s.used, closeTo(2000 / 3000, 1e-9));
    expect(s.state, DueState.ok);

    // 15% of 3,000 km is 450 km: due soon from 2,550 km after.
    final soon = statusOf(
      CareItem.engineOil,
      [oil],
      odometer: 12600,
      today: DateTime(2026, 2, 1),
    );
    expect(soon.state, DueState.dueSoon);

    final over = statusOf(
      CareItem.engineOil,
      [oil],
      odometer: 13100,
      today: DateTime(2026, 2, 1),
    );
    expect(over.state, DueState.overdue);
    expect(over.kmLeft, -100);
  });

  test('a day-only item (tyre pressure) is due soon two days out', () {
    final tyres = record(CareItem.tyres, DateTime(2026, 3, 1));
    expect(
      statusOf(
        CareItem.tyres,
        [tyres],
        odometer: null,
        today: DateTime(2026, 3, 10),
      ).state,
      DueState.ok,
    );
    final s = statusOf(
      CareItem.tyres,
      [tyres],
      odometer: null,
      today: DateTime(2026, 3, 13),
    );
    expect(s.daysLeft, 2);
    expect(s.state, DueState.dueSoon);
  });

  test('the latest record counts, whatever order they were saved in', () {
    final s = statusOf(
      CareItem.chainLube,
      [
        record(CareItem.chainLube, DateTime(2026, 3, 20), odo: 12500, id: '2'),
        record(CareItem.chainLube, DateTime(2026, 3, 1), odo: 12000, id: '1'),
      ],
      odometer: 12600,
      today: DateTime(2026, 3, 21),
    );
    expect(s.last!.id, '2');
    expect(s.kmLeft, 500);
  });

  test('an item switched off is not listed; a changed interval is used', () {
    final statuses = careStatuses(
      records: const [],
      intervals: {
        CareItem.battery: const CareInterval(),
        CareItem.engineOil: const CareInterval(everyKm: 2000),
      },
      odometer: null,
      bike: testBike,
      today: DateTime(2026, 1, 1),
    );
    expect(statuses.map((s) => s.item), isNot(contains(CareItem.battery)));
    expect(
      statuses.firstWhere((s) => s.item == CareItem.engineOil).interval,
      const CareInterval(everyKm: 2000),
    );
  });

  test('km across an odometer rollover', () {
    // 5 digits: 99,800 → 300 is 500 km, not a mistake.
    expect(kmBetween(99800, 300, testBike), 500);
    // A small drop is a mistyped reading, not negative km.
    expect(kmBetween(12000, 11900, testBike), 0);
    final s = statusOf(
      CareItem.engineOil,
      [record(CareItem.engineOil, DateTime(2026, 1, 1), odo: 99800)],
      odometer: 300,
      today: DateTime(2026, 1, 20),
    );
    expect(s.kmLeft, 2500);
  });

  test('the bike\'s latest reading comes from the log or a care record, '
      'whichever is newer', () {
    final log = [
      RefuelEntry(
        id: '1',
        date: DateTime(2026, 1, 1),
        odometer: 12000,
        amount: 100,
        pricePerLitre: 100,
      ),
    ];
    expect(latestOdometerReading(log, const []), 12000);
    expect(
      latestOdometerReading(log, [
        record(CareItem.chainLube, DateTime(2026, 1, 5), odo: 12300),
      ]),
      12300,
    );
    expect(
      latestOdometerReading(log, [
        record(CareItem.chainLube, DateTime(2025, 12, 5), odo: 11000),
      ]),
      12000,
    );
  });
}
