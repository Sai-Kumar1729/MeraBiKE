import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

RefuelEntry _fill(String id, DateTime date, double amount) =>
    RefuelEntry(id: id, date: date, amount: amount, pricePerLitre: 100);

void main() {
  final log = <LogEntry>[
    _fill('a', DateTime(2026, 12, 1, 9), 200),
    _fill('b', DateTime(2026, 12, 7, 20), 100),
    _fill('c', DateTime(2026, 12, 8), 300),
    _fill('d', DateTime(2026, 12, 31), 150),
    // A plain odometer reading spends nothing and isn't a fill.
    RefuelEntry(
      id: 'r',
      date: DateTime(2026, 12, 9),
      amount: 0,
      pricePerLitre: 100,
      odometer: 12000,
    ),
    _fill('n', DateTime(2026, 11, 30), 500),
  ];

  test('a month splits into weeks of 1–7, 8–14, … and the rest', () {
    final weeks = weeklySpend(log, 2026, 12);
    expect(weeks.map((w) => (w.start.day, w.end.day)), [
      (1, 7),
      (8, 14),
      (15, 21),
      (22, 28),
      (29, 31),
    ]);
    expect(weeks.map((w) => w.rupees), [300, 300, 0, 0, 150]);
    expect(weeks.map((w) => w.fills), [2, 1, 0, 0, 1]);
    expect(weeks.first.litres, closeTo(3, 1e-9));
    // A 28-day February has exactly four weeks.
    expect(weeklySpend(log, 2027, 2), hasLength(4));
  });

  test('a week splits into its days', () {
    final days = dailySpend(log, DateTime(2026, 12, 1), DateTime(2026, 12, 7));
    expect(days, hasLength(7));
    expect(days.first.rupees, 200);
    expect(days.last.rupees, 100);
    expect(days.where((d) => d.fills == 0), hasLength(5));
  });

  test('readings are not fills', () {
    expect(log.fills.map((r) => r.id), ['a', 'b', 'c', 'd', 'n']);
    expect((log[4] as RefuelEntry).isReading, isTrue);
  });
}
