import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

void main() {
  testWidgets('the whole journey: a checkpoint, a top-up, then the mileage '
      'reveal', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);

    // 1. The first checkpoint. A new rider types the price once.
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    expect(find.text('Checkpoint saved. Measuring from here!'), findsOneWidget);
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
    // 4.7 L measured is "good", not yet "very good": the range is the
    // headline, the middle figure only in "how it was worked out".
    expect(find.text('40.6–54.9'), findsOneWidget);
    expect(find.text('Your real mileage is in this range'), findsOneWidget);
    expect(find.text('46.6'), findsOneWidget);
    expect(find.text('km/L, middle'), findsOneWidget);
    expect(accuracyScale('Accuracy: Good, 4.7'), findsOneWidget);
    expect(
      find.text(
        'Keep logging: about 3.3 L more fuel to a checkpoint gives one '
        'exact number.',
      ),
      findsOneWidget,
    );
    expect(find.text('220 km'), findsOneWidget);
    expect(find.text('₹1.93–2.61 per km'), findsOneWidget);
    expectPlainWords(tester, screen: 'Mileage reveal');

    await h.tap(tester, find.text('Done'));
    expect(find.text('YOUR MILEAGE'), findsOneWidget);
    expect(find.text('40.6–54.9'), findsOneWidget);
    expect(
      find.text('Your real mileage is in this range · Accuracy: Good'),
      findsOneWidget,
    );
    expect(find.textContaining('Keep logging: about 3.3 L'), findsOneWidget);
    // The closing checkpoint's fill starts the next measurement.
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
    expect(find.text('New measurement'), findsOneWidget);
    expect(find.text('50.9'), findsOneWidget);
    // The middles differ by 4.2 km/L, but the ranges (40.6–54.9 and
    // 44.2–59.9) overlap: no claim that it got better.
    expect(find.text('In the same range as last time'), findsOneWidget);
    expect(find.textContaining('better than last time'), findsNothing);
  });

  testWidgets('the gauge decides whether a refuel is a checkpoint', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('Log refuel').last);

    expect(find.text('Odometer'), findsNothing);
    expect(find.text('Add odometer reading'), findsOneWidget);
    // "Optional" never stands alone: it says when the reading is needed.
    expect(
      find.text(
        'Needed only at your checkpoint (1 bar): the km between two '
        'checkpoints is what counts.',
      ),
      findsOneWidget,
    );

    await h.tap(tester, gaugeReading('1 bar'));
    expect(
      find.text(
        'Checkpoint: this completes your measurement and shows your mileage.',
      ),
      findsOneWidget,
    );
    expect(find.text('Odometer'), findsOneWidget);
    expectPlainWords(tester, screen: 'Log refuel at a checkpoint');

    await h.tap(tester, gaugeReading('2 bars'));
    expect(find.textContaining('Checkpoint:'), findsNothing);
    expect(find.text('Odometer'), findsNothing);

    await h.tap(tester, gaugeReading('Filled to full'));
    expect(find.textContaining('Checkpoint:'), findsNothing);
  });

  testWidgets('a checkpoint needs a fresh odometer reading', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('Log refuel').last);
    await h.tap(tester, find.text('₹200'));
    await h.tap(tester, gaugeReading('1 bar'));
    expect(find.widgetWithText(TextField, '83336'), findsOneWidget);
    await h.tap(tester, find.text('Save refuel'));

    expect(find.textContaining('Update the odometer'), findsOneWidget);
    expect(h.state.log, hasLength(5), reason: 'nothing saved');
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
    await h.launchWithOwnerData(tester);

    expect(find.text('Measuring…'), findsOneWidget);
    expect(find.text('2.4 L'), findsOneWidget);
    expect(find.text('One measurement looks unusual'), findsOneWidget);
    expectPlainWords(tester, screen: 'Home mid-measurement');
  });

  testWidgets('an unusual measurement asks plain questions by direction; '
      'keeping it gives the result', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('One measurement looks unusual'));

    // 32.1 km/L is below the placeholder Glamour range (40–65).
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
    expect(find.text('₹3.29–3.93'), findsOneWidget);
    expect(find.text('One measurement looks unusual'), findsNothing);
  });

  testWidgets('History lists every refuel once, checkpoints marked', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.tap(tester, find.text('History'));

    expect(find.byIcon(Icons.flag_rounded), findsNWidgets(2));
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
    expect(find.text('45.0'), findsOneWidget);
    expect(find.textContaining('last time'), findsNothing);
    expect(accuracyScale('Accuracy: Rough'), findsOneWidget);
  });

  testWidgets('fixing an old checkpoint after changing the refuel habit keeps '
      'its measurement', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await tester.runAsync(
      () =>
          h.state.saveBike(h.state.bike!, checkpoint: const AnchorLevel.full()),
    );
    await h.tap(tester, find.text('History'));
    await h.tap(tester, find.textContaining('83,050 km'));
    expect(find.textContaining('Checkpoint:'), findsOneWidget);
    await h.enter(tester, 'Amount paid', '120');
    await h.tap(tester, find.text('Save changes'));

    final first = h.state.log.first as RefuelEntry;
    expect(first.amount, 120);
    expect(first.isAnchor, isTrue);
    expect(h.state.analysis!.chains.first.kmpl, isNotNull);
  });
}
