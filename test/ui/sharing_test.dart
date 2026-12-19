import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

void main() {
  final today = DateTime(2026, 11, 24);

  testWidgets('nothing is shared or tracked until the rider says yes', (
    tester,
  ) async {
    final h = AppHarness(sharing: true);
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Insights'));
    await h.tap(tester, find.text('Home'));

    expect(h.community.shares, 0);
    expect(h.usage.enabled, isFalse);
    expect(h.usage.events, isEmpty);
  });

  testWidgets('after the first result, Home asks once; "Not now" is final', (
    tester,
  ) async {
    final h = AppHarness(sharing: true);
    await h.launchWithOwnerData(tester, today: today);
    // The only result so far is unusual: nothing to compare yet.
    expect(find.text('How does your bike compare?'), findsNothing);

    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Home'));
    // Home shows one line at a time: the milestones the result earned come
    // first.
    expect(find.text('How does your bike compare?'), findsNothing);
    await h.tap(tester, find.text('Nice'));
    expect(find.text('How does your bike compare?'), findsOneWidget);
    expectPlainWords(tester, screen: 'Home, sharing offer');

    await h.tap(tester, find.byTooltip('Not now'));
    expect(find.text('How does your bike compare?'), findsNothing);
    expect(h.state.shouldOfferSharing, isFalse);
    expect(h.community.shares, 0);
  });

  testWidgets('saying yes: the name is required, then the mileage is shared '
      'and usage stats start', (tester) async {
    final h = AppHarness(sharing: true);
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Home'));
    await h.tap(tester, find.text('Nice'));
    await h.tap(tester, find.text('How does your bike compare?'));

    expect(find.text('Sharing and privacy'), findsOneWidget);
    // Both choices start off.
    final switches = tester.widgetList<SwitchListTile>(
      find.byType(SwitchListTile),
    );
    expect(switches.every((s) => !s.value), isTrue);
    expectPlainWords(tester, screen: 'Sharing and privacy');

    await h.tap(tester, find.text('Share my mileage'));
    expectAllLabelled(tester, screen: 'Sharing and privacy');
    await h.tap(tester, find.text('Save'));
    expect(find.text('Enter the name to be announced by'), findsOneWidget);
    expect(h.community.shares, 0);

    await h.enter(tester, 'Your name', 'Ravi Kumar');
    await h.tap(tester, find.text('Share how I use the app'));
    await h.tap(tester, find.text('Save'));
    await tester.runAsync(h.state.shared);
    await h.settle(tester);

    expect(find.text('Thanks for sharing'), findsOneWidget);
    final shared = h.community.shared!;
    expect(shared['name'], 'Ravi Kumar');
    expect(shared['model'], 'Hero Glamour');
    expect(shared['listed'], isTrue);
    expect(shared['kmpl'], 32.1);
    expect(shared['ranks'], isTrue);
    expect(shared.keys, isNot(contains('phone')));
    expect(h.usage.enabled, isTrue);

    await h.tap(tester, find.text('Garage'));
    expect(h.usage.events.last.$1, 'tab_opened');
    expect(h.usage.events.last.$2, {'tab': 'garage'});
    // Not offered again.
    expect(h.state.shouldOfferSharing, isFalse);
  });

  testWidgets('a new result updates the shared record; deleting takes it '
      'down and stops usage stats', (tester) async {
    final h = AppHarness(sharing: true);
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await tester.runAsync(
      () => h.state.saveSharing(results: true, usageStats: true, name: 'Ravi'),
    );
    await tester.runAsync(h.state.shared);
    final before = h.community.shares;

    await h.tap(tester, find.text('Home'));
    await h.logRefuel(tester, amount: '100', gauge: '1 bar', odometer: 83415);
    await tester.runAsync(h.state.shared);
    expect(h.community.shares, before + 1);
    expect((h.community.shared!['results']! as List), hasLength(2));
    expect(h.usage.events.map((e) => e.$1), contains('result_shown'));

    await h.tap(tester, find.text('Done'));
    await h.openSettings(tester);
    expect(find.text('Sharing your mileage and app usage'), findsOneWidget);
    await h.tap(tester, find.text('Sharing and privacy'));
    await h.tap(tester, find.text("Delete what I've shared"));
    await h.tap(tester, find.text('Delete'));

    expect(h.community.shared, isNull);
    expect(h.community.withdrawals, 1);
    expect(h.usage.enabled, isFalse);
    expect(h.usage.resets, greaterThan(0));
    expect(h.state.sharesResults, isFalse);
    expect(find.text("Delete what I've shared"), findsNothing);
  });

  testWidgets('bike rankings: models by real mileage, the rider\'s bike '
      'marked, the rest waiting for riders', (tester) async {
    final h = AppHarness(sharing: true);
    h.community.stats = const [
      ModelStats(
        model: 'Bajaj Platina 100',
        riders: 12,
        averageLow: 61.2,
        averageHigh: 70.4,
        averageKmpl: 65.5,
      ),
      ModelStats(
        model: 'Hero Glamour',
        riders: 14,
        averageLow: 44.0,
        averageHigh: 55.1,
        averageKmpl: 49.2,
      ),
      ModelStats(
        model: 'TVS Radeon',
        riders: 2,
        averageLow: 60.0,
        averageHigh: 70.0,
        averageKmpl: 65.0,
      ),
    ];
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Insights'));
    await tester.scrollUntilVisible(
      find.text('Bike rankings'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Clear of the floating "Log refuel" button.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await h.settle(tester);
    await h.tap(tester, find.text('Bike rankings'));

    expect(find.text('Bajaj Platina 100'), findsOneWidget);
    expect(find.text('61.2–70.4'), findsOneWidget);
    expect(find.text('Your bike · 14 riders'), findsOneWidget);
    expect(find.text('2 of 10 riders'), findsOneWidget);
    // Not sharing yet: an invitation, not a requirement.
    expect(find.text('Add your bike'), findsOneWidget);
    expectPlainWords(tester, screen: 'Bike rankings');
    final platina = tester.getTopLeft(find.text('Bajaj Platina 100')).dy;
    final glamour = tester.getTopLeft(find.text('Hero Glamour')).dy;
    expect(platina, lessThan(glamour));
  });

  testWidgets('no rankings on offer until a model has 10 riders, or when '
      'they can\'t be loaded', (tester) async {
    final h = AppHarness(sharing: true);
    h.community.stats = const [
      ModelStats(
        model: 'Hero Glamour',
        riders: 9,
        averageLow: 44.0,
        averageHigh: 55.1,
        averageKmpl: 49.2,
      ),
    ];
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Insights'));
    await tester.scrollUntilVisible(
      find.text('Fuel comparison'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await h.settle(tester);
    expect(find.text('Bike rankings'), findsNothing);
    expect(find.text('Other riders'), findsNothing);
    expect(h.state.rankingsReady, isFalse);
  });

  testWidgets('a build without a cloud has no sharing at all', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Home'));
    expect(find.text('How does your bike compare?'), findsNothing);
    await h.openSettings(tester);
    expect(find.text('Sharing and privacy'), findsNothing);
    expect(find.text('Privacy'), findsOneWidget);
  });
}
