import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

void main() {
  final today = DateTime(2026, 11, 24);

  testWidgets('Garage: the bike, its care and papers, in plain words', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));

    expect(find.text('Hero Glamour'), findsOneWidget);
    // The latest odometer reading, from the owner's refuels.
    expect(find.text('83,336'), findsOneWidget);
    expect(find.text('Bike care'), findsOneWidget);
    expect(find.text('Engine oil'), findsOneWidget);
    expect(find.text('Drive chain lube'), findsOneWidget);
    expect(find.text('Log it'), findsWidgets);
    expectPlainWords(tester, screen: 'Garage');
  });

  testWidgets('logging an oil change starts its countdown and earns a '
      'milestone, celebrated once', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Engine oil'));
    expect(
      find.text('Log your last oil change so the countdown can start.'),
      findsOneWidget,
    );
    await h.enter(tester, 'Note', 'Castrol 10W-30');
    await h.tap(tester, find.text('Save'));

    expect(find.text('Engine oil logged'), findsOneWidget);
    final oil = h.state.careRecords.single;
    expect(
      (oil.item, oil.odometer, oil.note),
      (CareItem.engineOil, 83336, 'Castrol 10W-30'),
    );
    // Hero's schedule for the Glamour: oil every 6,000 km (or 180 days).
    expect(find.text('Due in 6,000 km or 180 days'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);

    await h.tap(tester, find.text('Home'));
    expect(find.text('Milestone: Caring owner'), findsOneWidget);
    await h.celebrateMilestones(tester);
    expect(find.text('Milestone: Caring owner'), findsNothing);
    expect(h.state.newMilestones, isEmpty);
  });

  testWidgets('a care interval can be changed or switched off', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Battery check'));
    // Battery is counted in days only; empty both and it is off.
    for (final field in find.widgetWithText(TextField, 'Every').evaluate()) {
      await tester.enterText(find.byWidget(field.widget), '');
    }
    await h.tap(tester, find.text('Save reminder'));

    expect(h.state.careIntervals[CareItem.battery]!.isOff, isTrue);
    await h.tap(tester, find.byTooltip('Back'));
    expect(find.text('Battery check'), findsNothing);
  });

  testWidgets('a service can tick off care done at the same visit', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Log a service'));
    await h.enter(tester, 'Odometer at the service', '83400');
    await h.tap(tester, find.widgetWithText(FilterChip, 'Engine oil'));
    await h.tap(tester, find.widgetWithText(FilterChip, 'Air filter'));
    await h.tap(tester, find.text('Save service'));

    expect(h.state.log.whereType<ServiceEvent>(), hasLength(1));
    expect(
      h.state.careRecords.map((r) => (r.item, r.odometer)),
      unorderedEquals([
        (CareItem.engineOil, 83400),
        (CareItem.airFilter, 83400),
      ]),
    );
  });

  testWidgets('bike details: nickname and number plate', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.byTooltip('Edit bike details'));
    await h.enter(tester, 'Nickname', 'Kaali');
    await h.enter(tester, 'Registration number', 'ts09ab1234');
    await h.tap(tester, find.text('Save'));

    expect(find.text('Kaali'), findsOneWidget);
    expect(find.text('TS09AB1234'), findsOneWidget);
    expect(h.state.bikeName, 'Kaali');
  });

  testWidgets('the picture follows the engine size: a listed model by its '
      'cc, an unlisted bike by the rider\'s answer (v4.1.5)', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    // The Glamour is 124.7 cc: the commuter picture; no colour to pick.
    expect(h.state.engineSize, EngineSize.below150);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.byTooltip('Edit bike details'));
    expect(find.text('Colour'), findsNothing);
    await h.tap(tester, find.text('Save'));

    final fresh = AppHarness();
    await fresh.launchFresh(tester);
    await fresh.tap(tester, find.text('Get started'));
    await fresh.aboutYou(tester);
    await fresh.pickBike(tester, "My bike isn't listed");
    expect(find.text('Engine size'), findsOneWidget);
    await fresh.enter(tester, 'Bike name', 'Royal Enfield Hunter 350');
    await fresh.tap(tester, find.text('150 cc or more'));
    await fresh.enter(tester, 'Tank capacity', '13');
    await fresh.tap(tester, find.text('Start measuring'));
    expect(fresh.state.engineSize, EngineSize.from150);
  });

  testWidgets('early in a month, Home offers last month\'s report until it '
      'is closed', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 12, 3));

    expect(find.text('Your November 2026 report'), findsOneWidget);
    await h.tap(tester, find.text('Your November 2026 report'));
    expect(find.text('₹1,208'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expectPlainWords(tester, screen: 'Monthly report');

    await h.tap(tester, find.text('Got it'));
    expect(find.text('Your November 2026 report'), findsNothing);
  });

  testWidgets('the home-screen widget is told what Home shows', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    expect(h.bridge.widget, ('Measuring…', '2.4 L logged so far'));

    await h.acceptUnusual(tester);
    expect(h.bridge.widget, ('32.1 km/L', '29.5–35.2 km/L · Very good'));
  });

  testWidgets('with animations off, the reveal shows everything at once', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);

    await h.tap(tester, find.text('Log refuel').last);
    await h.enter(tester, 'Amount paid', '100');
    await h.tap(tester, gaugeReading('1 bar'));
    await h.enter(tester, 'Odometer', '83415');
    await h.tap(tester, find.text('Save refuel'));
    // One frame, no settling: the final range is already there. Rough
    // accuracy shows the range, not one number.
    await tester.pump();
    expect(find.text('34.7–64.0'), findsOneWidget);
    expect(find.text('34.7–64.0 km/L'), findsOneWidget); // this measurement
    expect(accuracyScale('Accuracy: Rough'), findsOneWidget);
  });

  testWidgets('Back works everywhere: Settings, a form, and the system back '
      'button', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);

    await h.openSettings(tester);
    expect(find.text('Appearance'.toUpperCase()), findsOneWidget);
    await h.tap(tester, find.byTooltip('Back'));
    expect(find.text('Measuring…'), findsOneWidget);

    await h.tap(tester, find.text('Log refuel').last);
    expect(find.text('Save refuel'), findsOneWidget);
    // Android's back button.
    await tester.binding.handlePopRoute();
    await h.settle(tester);
    expect(find.text('Save refuel'), findsNothing);
    expect(find.text('Measuring…'), findsOneWidget);

    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Engine oil'));
    expect(find.text('Remind me'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await h.settle(tester);
    expect(find.text('Remind me'), findsNothing);
    // Back on Garage: the oil row, no longer the oil screen's title too.
    expect(find.text('Engine oil'), findsOneWidget);
  });
}
