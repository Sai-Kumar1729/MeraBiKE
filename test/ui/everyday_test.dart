import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

void main() {
  testWidgets('the whole journey: a reading, a top-up, then the mileage '
      'reveal', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);

    // 1. The first odometer + gauge reading. A new rider types the price
    // once.
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    expect(find.text('Saved. Measuring starts here!'), findsOneWidget);
    expect(find.text('Measuring…'), findsOneWidget);
    expect(find.text('1.9 L'), findsOneWidget);

    // 2. A top-up: only the amount.
    await h.logRefuel(tester, amount: '300');
    expect(find.text('Refuel saved'), findsOneWidget);
    expect(find.text('4.7 L'), findsOneWidget);
    expect((h.state.log.last as RefuelEntry).odometer, isNull);

    // 3. Back at 1 bar: 220 km on ₹500 at ₹106/L.
    await h.logRefuel(tester, amount: '150', gauge: '1 bar', odometer: 12220);
    expect(find.text("Your bike's real mileage"), findsOneWidget);
    // ±15%: "good", not yet "very good". The range is the headline, and no
    // middle figure or maths is shown.
    expect(find.text('40.6–54.9'), findsOneWidget);
    expect(find.text('Your real mileage is in this range'), findsOneWidget);
    expect(find.text('46.6'), findsNothing);
    expect(find.textContaining('÷'), findsNothing);
    expect(accuracyScale('Accuracy: Good'), findsOneWidget);
    expect(
      find.text('Keep logging: a few more refuels give one exact number.'),
      findsOneWidget,
    );
    // This measurement on its own, below.
    expect(find.text('40.6–54.9 km/L'), findsOneWidget);
    expect(find.textContaining('220 km ridden'), findsOneWidget);
    expect(find.text('₹1.93–2.61 per km'), findsOneWidget);
    expectPlainWords(tester, screen: 'Mileage reveal');

    await h.tap(tester, find.text('Done'));
    expect(find.text('YOUR MILEAGE'), findsOneWidget);
    expect(find.text('40.6–54.9'), findsOneWidget);
    expect(
      find.text('Your real mileage is in this range · Accuracy: Good'),
      findsOneWidget,
    );
    expect(find.textContaining('Keep logging: a few more'), findsOneWidget);
    // The closing refuel's fill starts the next measurement.
    expect(find.text('Next measurement: 1.4 L so far'), findsOneWidget);
    expectPlainWords(tester, screen: 'Home with a result');
  });

  testWidgets('a second result is compared with the first', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    await h.logRefuel(tester, amount: '300');
    await h.logRefuel(tester, amount: '150', gauge: '1 bar', odometer: 12220);
    await h.tap(tester, find.text('Done'));

    // 150 + 350 = ₹500 again, over 240 km: 50.9 km/L.
    await h.logRefuel(tester, amount: '350');
    await h.logRefuel(tester, amount: '200', gauge: '1 bar', odometer: 12460);
    expect(find.text('Your mileage now'), findsOneWidget);
    // The headline is everything since the service: 460 km on 9.43 L,
    // ±7.5%, so one number.
    expect(find.text('48.8'), findsOneWidget);
    // This measurement: 240 km, 44.2–59.9. Its middle is 4.2 km/L above the
    // first's, but the ranges overlap: no claim that it got better.
    expect(find.text('44.2–59.9 km/L'), findsOneWidget);
    expect(find.text('In the same range as last time'), findsOneWidget);
    expect(find.textContaining('better than last time'), findsNothing);
  });

  testWidgets('a first refuel without the odometer asks once whether to add '
      'it (owner, v4.1.4)', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);
    await h.tap(tester, find.text('Log refuel').last);
    await h.enter(tester, 'Amount paid', '200');
    await h.enter(tester, 'Petrol price', '106');
    expect(
      find.text('Your mileage needs the odometer now and at a later refuel.'),
      findsOneWidget,
    );
    await h.tap(tester, find.text('Save refuel'));
    expect(find.text('Add the odometer and gauge?'), findsOneWidget);
    expect(
      find.textContaining('missing the odometer and the gauge'),
      findsOneWidget,
    );

    // "Add them" goes back to the form, nothing saved.
    await h.tap(tester, find.text('Add them'));
    expect(h.state.log, isEmpty);
    await h.tap(tester, gaugeReading('1 bar'));
    await h.enter(tester, 'Odometer', '12000');
    await h.tap(tester, find.text('Save refuel'));
    expect(find.text('Add the odometer and gauge?'), findsNothing);
    expect(h.state.analysis!.openChain, isNotNull);

    // Once a measurement is running, plain refuels save without asking.
    await h.tap(tester, find.text('Log refuel').last);
    await h.enter(tester, 'Amount paid', '100');
    await h.tap(tester, find.text('Save refuel'));
    expect(find.text('Add the odometer and gauge?'), findsNothing);
    expect(h.state.log, hasLength(2));
  });

  testWidgets('the odometer is always there; with a gauge reading it '
      'completes the measurement', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('Log refuel').last);

    // Never hidden, never required (owner, Dec 2026).
    expect(find.text('Odometer'), findsOneWidget);
    expect(find.text('Add odometer reading'), findsNothing);
    expect(
      find.text(
        "Shows your last reading: change it to today's. Your "
        'mileage needs it.',
      ),
      findsOneWidget,
    );

    // At the rider's usual level, "just dropped" is ticked for them.
    await h.tap(tester, gaugeReading('1 bar'));
    CheckboxListTile tick() =>
        tester.widget(find.byKey(const ValueKey('just-dropped')));
    expect(tick().value, isTrue);
    expect(find.text('Just dropped to 1 bar'), findsOneWidget);
    // The odometer still shows the last reading: nothing to complete yet.
    expect(find.textContaining('completes your measurement'), findsNothing);

    await h.enter(tester, 'Odometer', '83400');
    expect(
      find.text('This completes your measurement: your mileage comes next.'),
      findsOneWidget,
    );
    expectPlainWords(tester, screen: 'Log refuel with a reading');

    // Any level completes it; away from the usual level it isn't ticked.
    await h.tap(tester, gaugeReading('2 bars'));
    expect(tick().value, isFalse);
    expect(find.textContaining('completes your measurement'), findsOneWidget);

    await h.tap(tester, gaugeReading('Ran out'));
    expect(find.byKey(const ValueKey('just-dropped')), findsNothing);
    expect(find.textContaining('completes your measurement'), findsOneWidget);

    await h.tap(tester, gaugeReading("Didn't look"));
    expect(find.textContaining('completes your measurement'), findsNothing);
  });

  testWidgets('an odometer left at the last reading is saved as not read', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('Log refuel').last);
    await h.tap(tester, find.text('₹200'));
    await h.tap(tester, gaugeReading('1 bar'));
    expect(find.widgetWithText(TextField, '83336'), findsOneWidget);
    await h.tap(tester, find.text('Save refuel'));

    expect(find.text('Refuel saved'), findsOneWidget);
    final saved = h.state.log.last as RefuelEntry;
    expect(saved.odometer, isNull);
    expect(saved.gaugeBars, 1);
    expect(saved.justDropped, isTrue);
    expect(saved.isAnchor, isFalse);
  });

  testWidgets('a different level completes a measurement too', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    // The Glamour's gauge has 7 bars of 10/7 L. 83308 at 1 bar (1.43 L) +
    // 1.38 L logged; now 3 bars (2.5 bars' worth, 3.57 L) at 83380: too
    // little burned to say, so it ends without a result.
    await h.logRefuel(tester, amount: '100', gauge: '3 bars', odometer: 83380);
    final chain = h.state.analysis!.chains[1];
    expect(chain.end?.id, h.state.log.last.id);
    expect(chain.endReading!.litres, closeTo(2.5 * 10 / 7, 1e-9));
  });

  testWidgets('fuel type starts at the last one used and is saved', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('Log refuel').last);
    expect(find.text('₹116/L · Regular · Today'), findsOneWidget);

    await h.tap(tester, find.text('Price, fuel type and date'));
    await h.tap(tester, find.text('Premium'));
    await h.tap(tester, find.text('₹200'));
    await h.tap(tester, find.text('Save refuel'));

    final saved = h.state.log.last as RefuelEntry;
    expect(saved.amount, 200);
    expect(saved.odometer, isNull);
    expect(saved.grade, FuelGrade.premium);
    expect(h.state.lastFuelGrade, FuelGrade.premium);
  });

  testWidgets('Home mid-measurement: progress and one quiet line about the '
      'unusual result', (tester) async {
    final h = AppHarness();
    // Mid-month: no monthly report on offer.
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));

    expect(find.text('Measuring…'), findsOneWidget);
    expect(find.text('2.4 L'), findsOneWidget);
    expect(find.text('One measurement looks unusual'), findsOneWidget);
    expectPlainWords(tester, screen: 'Home mid-measurement');
  });

  testWidgets('an unusual measurement asks plain questions by direction; '
      'keeping it gives the result', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    await h.tap(tester, find.text('One measurement looks unusual'));

    // 32.1 km/L is below the Glamour's expected range (39–75).
    expect(find.text('Unusual'), findsOneWidget);
    expect(find.text('Lower than usual for a Hero Glamour.'), findsOneWidget);
    expect(find.text('Logged a fill twice or a wrong amount?'), findsOneWidget);
    expect(find.text('Missed a refuel?'), findsNothing);
    expect(find.text('Measuring'), findsOneWidget);
    expectPlainWords(tester, screen: 'History');

    await h.tap(tester, find.text('My bike may need attention'));
    expect(find.text('Done'), findsOneWidget);

    await h.tap(tester, find.text('Home'));
    // 8.03 L measured is "very good": one number, with its range under it.
    expect(find.text('32.1'), findsOneWidget);
    expect(
      find.text('Range 29.5–35.2 km/L · Accuracy: Very good'),
      findsOneWidget,
    );
    // Cost per km lives in Insights; Home has this month's spend (v4.1.4).
    expect(find.text('₹3.29–3.93'), findsNothing);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('One measurement looks unusual'), findsNothing);
  });

  testWidgets('History lists every refuel once, readings marked, each '
      'with an edit pencil', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('History'));

    expect(find.byIcon(Icons.flag_rounded), findsNWidgets(2));
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(5));
    expect(find.textContaining('1 bar, just dropped'), findsNWidgets(2));
    expect(find.textContaining('₹416'), findsOneWidget);
    expect(find.textContaining('₹116'), findsNWidgets(2));
  });

  testWidgets('an unusual result is not the "last time" a new result is '
      'compared with', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);

    // 107 km on the 2.38 L logged since 12 Nov: 45.0 km/L, in range.
    await h.logRefuel(tester, amount: '100', gauge: '1 bar', odometer: 83415);
    expect(find.text("Your bike's real mileage"), findsOneWidget);
    expect(find.text('34.7–64.0'), findsOneWidget);
    expect(find.textContaining('last time'), findsNothing);
    expect(accuracyScale('Accuracy: Rough'), findsOneWidget);
  });

  testWidgets('fixing an old refuel after changing the refuel habit keeps '
      'its measurement', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await tester.runAsync(
      () =>
          h.state.saveBike(h.state.bike!, checkpoint: const AnchorLevel.full()),
    );
    await h.tap(tester, find.text('History'));
    await h.tap(tester, find.textContaining('83,050 km'));
    await h.enter(tester, 'Amount paid', '120');
    await h.tap(tester, find.text('Save changes'));

    final first = h.state.log.first as RefuelEntry;
    expect(first.amount, 120);
    expect(first.isAnchor, isTrue);
    expect(first.justDropped, isTrue, reason: 'kept, though not the habit now');
    expect(h.state.analysis!.chains.first.kmpl, isNotNull);
  });
}
