import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/fake_cloud.dart';
import 'harness.dart';

void main() {
  testWidgets('a new install opens on a calm welcome, with no data', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchFresh(tester, cloud: FakeCloud());

    expect(find.text("Know your bike's real mileage"), findsOneWidget);
    expect(h.state.bike, isNull);
    expect(h.state.log, isEmpty);
    expectPlainWords(tester, screen: 'Welcome');

    await h.tap(tester, find.text('Get started'));
    expect(find.text('Keep your data safe'), findsOneWidget);
    expect(find.text('Skip for now'), findsOneWidget);
    expectPlainWords(tester, screen: 'Sign in');

    await h.tap(tester, find.text('Skip for now'));
    expect(find.text('Which bike do you ride?'), findsOneWidget);
    expect(find.text('When do you usually refuel?'), findsOneWidget);
    expectPlainWords(tester, screen: 'Your bike');

    await h.pickBike(tester, 'Hero Glamour');
    await h.tap(tester, find.text('Start measuring'));

    // The short tour, once: four pages, Skip on all but the last.
    expect(find.text('Log every refuel'), findsOneWidget);
    expect(find.text('Skip').hitTestable(), findsOneWidget);
    expectPlainWords(tester, screen: 'Tour, refuels');
    await h.tap(tester, find.text('Next'));
    expect(find.text('Your checkpoint: 1 bar'), findsOneWidget);
    expect(
      find.textContaining('Only then, type the odometer reading.'),
      findsOneWidget,
    );
    expect(find.text('Odometer: at checkpoints only'), findsOneWidget);
    expectPlainWords(tester, screen: 'Tour, checkpoint');
    await h.tap(tester, find.text('Next'));
    expect(find.text('Checkpoint to checkpoint'), findsOneWidget);
    expectPlainWords(tester, screen: 'Tour, measuring');
    await h.tap(tester, find.text('Next'));
    expect(find.text('A range first, then one number'), findsOneWidget);
    expect(find.text('Skip').hitTestable(), findsNothing);
    expectPlainWords(tester, screen: 'Tour, accuracy');
    await h.tap(tester, find.text('Start logging'));
    expect(h.state.tourSeen, isTrue);
    expect(h.state.shouldOfferTour, isFalse);

    expect(find.text("Let's find your real mileage"), findsOneWidget);
    expect(
      find.text(
        'Refuel when your gauge drops to 1 bar. That is your first '
        'checkpoint.',
      ),
      findsOneWidget,
    );
    expectPlainWords(tester, screen: 'Home, first open');
    // Nothing to lose yet, so no sign-in nudge and no warnings.
    expect(find.text('Keep your data safe'), findsNothing);
    expect(find.text('One measurement looks unusual'), findsNothing);

    expect(h.state.bike!.model, 'Hero Glamour');
    expect(h.state.checkpointLevel, const AnchorLevel.bars(1));
    expect(h.state.log, isEmpty);
  });

  testWidgets('without an account service, sign-in is not offered', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));

    expect(find.text('Which bike do you ride?'), findsOneWidget);
    expect(find.text('Skip for now'), findsNothing);
  });

  testWidgets('a bike that is not listed: its name, a full-tank habit, and a '
      'wide range so only clear mistakes are questioned', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));
    await h.pickBike(tester, "My bike isn't listed");
    await h.enter(tester, 'Bike name', 'Bajaj Pulsar 150');
    await h.enter(tester, 'Tank capacity', '15');
    await h.tap(tester, find.text('I fill the tank full'));
    await h.tap(tester, find.text('Start measuring'));
    // The tour speaks the rider's habit.
    await h.tap(tester, find.text('Next'));
    expect(find.text('Your checkpoint: a full tank'), findsOneWidget);
    await h.tap(tester, find.text('Skip'));

    final bike = h.state.bike!;
    expect(bike.model, 'Bajaj Pulsar 150');
    expect(bike.tankLitres, 15);
    expect((bike.expectedKmplMin, bike.expectedKmplMax), (25, 90));
    expect(h.state.checkpointLevel, const AnchorLevel.full());
    expect(
      find.text('Fill the tank full. That is your first checkpoint.'),
      findsOneWidget,
    );
  });

  testWidgets('Skip ends the tour for good; Settings can replay it', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester); // skips the tour
    expect(h.state.tourSeen, isTrue);
    expect(find.text("Let's find your real mileage"), findsOneWidget);

    await h.openSettings(tester);
    await h.tap(tester, find.text('Take the tour'));
    expect(find.text('Log every refuel'), findsOneWidget);
    // Android's back button closes it too.
    await tester.binding.handlePopRoute();
    await h.settle(tester);
    expect(find.text('Log every refuel'), findsNothing);
    expect(find.text('Take the tour'), findsOneWidget);
  });

  testWidgets('riders who already have refuels are not toured unasked', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    expect(find.text('Log every refuel'), findsNothing);
    expect(h.state.shouldOfferTour, isFalse);
  });

  testWidgets('the bike question must be answered', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));
    await h.tap(tester, find.text('Start measuring'));

    expect(find.text('Pick your bike'), findsOneWidget);
    expect(h.state.bike, isNull);
  });
}
