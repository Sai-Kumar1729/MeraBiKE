import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';
import 'package:mera_bike/ui/app.dart';
import 'package:mera_bike/ui/loading_screen.dart';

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
    await h.aboutYou(tester);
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
    expect(find.text('The gauge and the odometer'), findsOneWidget);
    expect(find.text('Odometer: now and at a later refuel'), findsOneWidget);
    // No "only at 1 bar" rule: the rider's level is a tip, not a must.
    expect(find.textContaining('Only then'), findsNothing);
    await h.tap(tester, find.text('Next'));
    expect(find.text('Refuel at any level'), findsOneWidget);
    expect(
      find.textContaining('just as it drops to 1 bar gives the sharpest'),
      findsOneWidget,
    );
    expect(find.textContaining('÷'), findsNothing);
    expectPlainWords(tester, screen: 'Tour, any level');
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
        'Log every refuel: what you paid and the gauge before filling.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('just as it drops to 1 bar gives the sharpest'),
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

    expect(find.text('What should we call you?'), findsOneWidget);
    expect(find.text('Skip for now'), findsNothing);
  });

  testWidgets('a bike that is not listed: its name, a full-tank habit, and a '
      'wide range so only clear mistakes are questioned', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));
    await h.aboutYou(tester);
    await h.pickBike(tester, "My bike isn't listed");
    await h.enter(tester, 'Bike name', 'Royal Enfield Hunter 350');
    await h.enter(tester, 'Tank capacity', '15');
    await h.tap(tester, find.text('I fill the tank full'));
    await h.tap(tester, find.text('Start measuring'));
    // The tour speaks the rider's habit.
    await h.tap(tester, find.text('Next'));
    await h.tap(tester, find.text('Next'));
    expect(
      find.textContaining('Filling to the top gives the sharpest number.'),
      findsOneWidget,
    );
    await h.tap(tester, find.text('Skip'));

    final bike = h.state.bike!;
    expect(bike.model, 'Royal Enfield Hunter 350');
    expect(bike.tankLitres, 15);
    expect((bike.expectedKmplMin, bike.expectedKmplMax), (25, 90));
    expect(h.state.checkpointLevel, const AnchorLevel.full());
    expect(
      find.text('Filling to full whenever you can gives the sharpest number.'),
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
    await h.aboutYou(tester);
    await h.tap(tester, find.text('Start measuring'));

    expect(find.text('Pick your bike'), findsOneWidget);
    expect(h.state.bike, isNull);
  });

  testWidgets('setup asks the name and city, then once for the logs; the '
      "city's price starts the first refuel (owner, v4.1.4)", (tester) async {
    final h = AppHarness(sharing: true);
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));

    expect(find.text('What should we call you?'), findsOneWidget);
    expectAllLabelled(tester, screen: 'About you');
    await h.tap(tester, find.text('Next'));
    expect(find.text('Enter your name'), findsOneWidget);
    await h.enter(tester, 'Your name', 'Ravi Kumar');
    await h.tap(tester, find.byType(DropdownButtonFormField<String>));
    await h.tap(tester, find.text('Hyderabad').last);
    await h.tap(tester, find.text('Next'));

    expect(
      find.text('Please allow MeraBiKE to collect your logs'),
      findsOneWidget,
    );
    expect(
      find.text('Never your phone number, number plate or location.'),
      findsOneWidget,
    );
    expectPlainWords(tester, screen: 'Allow logs');
    await h.tap(tester, find.text('Allow'));
    expect(h.state.sharesLogs, isTrue);
    expect(h.state.sharesUsage, isTrue);

    await h.pickBike(tester, 'Hero Glamour');
    await h.tap(tester, find.text('Start measuring'));
    await h.tap(tester, find.text('Skip'));
    expect(h.state.riderName, 'Ravi Kumar');
    expect(h.state.city, 'Hyderabad');

    // Hyderabad's listed price, until the rider pays their own.
    await h.tap(tester, find.text('Log refuel').last);
    expect(find.textContaining('₹116.15/L'), findsOneWidget);
    await h.enter(tester, 'Amount paid', '200');
    await h.tap(tester, gaugeReading('1 bar'));
    await h.enter(tester, 'Odometer', '12000');
    await h.tap(tester, find.text('Save refuel'));

    // The logs went with the rider's yes: name, city, bike, refuels.
    await tester.runAsync(h.state.logsShared);
    final logs = h.community.logs!;
    expect(logs['name'], 'Ravi Kumar');
    expect(logs['city'], 'Hyderabad');
    expect(logs['model'], 'Hero Glamour');
    expect(logs['refuels'], 1);
    expect(logs['log'], contains('"odometer":12000'));
    expect(logs.toString(), isNot(contains('bikeRegistration')));

    // Turning it off deletes what was sent.
    await tester.runAsync(() => h.state.saveLogsSharing(false));
    expect(h.community.logs, isNull);
    expect(h.state.sharesUsage, isFalse);
  });

  testWidgets('"Not now" sends nothing', (tester) async {
    final h = AppHarness(sharing: true);
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    await tester.runAsync(h.state.logsShared);
    expect(h.state.logsAsked, isTrue);
    expect(h.state.sharesLogs, isFalse);
    expect(h.community.logs, isNull);
  });

  testWidgets('every launch: the loading screen with a tip for 1.5 s; a tap '
      'skips it (owner, v4.1.4)', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    // The harness starts without it; launch the real app again with it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MeraBikeApp(state: h.state));
    await tester.pump();
    expect(find.text('Did you know?'), findsOneWidget);
    expect(find.text('Tap to skip'), findsOneWidget);
    final tip = tester.widget<Text>(find.byKey(const Key('loading-tip')));
    expect(loadingTips(cloud: false), contains(tip.data));
    expectPlainWords(tester, screen: 'Loading');

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();
    expect(find.text('Did you know?'), findsNothing);
    expect(find.text('Log refuel'), findsWidgets);

    // A tap skips it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MeraBikeApp(state: h.state));
    await tester.pump();
    await tester.tap(find.text('Tap to skip'));
    await tester.pumpAndSettle();
    expect(find.text('Did you know?'), findsNothing);
  });

  testWidgets('after the tour, three pointers at Home\'s buttons, once; Skip '
      'ends them (v4.1.4)', (tester) async {
    final h = AppHarness(pointers: true);
    await h.launchFresh(tester);
    await h.tap(tester, find.text('Get started'));
    await h.aboutYou(tester);
    await h.pickBike(tester, 'Hero Glamour');
    await h.tap(tester, find.text('Start measuring'));
    await h.tap(tester, find.text('Skip')); // the tour

    expect(find.text('Log every refuel'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expectPlainWords(tester, screen: 'Pointer, log refuel');
    await h.tap(tester, find.text('Next'));
    expect(find.text('Odometer, any time'), findsOneWidget);
    await h.tap(tester, find.text('Next'));
    expect(find.text('Your Garage'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    await h.tap(tester, find.text('Got it'));
    expect(find.byKey(const Key('coach-bubble')), findsNothing);
    expect(h.state.pointersSeen, isTrue);
  });

  testWidgets('a rider who had the tour before sees only the pointers, and '
      'Skip ends them', (tester) async {
    final h = AppHarness(pointers: true);
    await h.launchWithOwnerData(tester);
    expect(find.text('Log every refuel'), findsOneWidget);
    await h.tap(tester, find.text('Skip'));
    expect(find.byKey(const Key('coach-bubble')), findsNothing);
    expect(h.state.pointersSeen, isTrue);
  });
}
