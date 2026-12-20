import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/backup_fixture.dart';
import '../support/fake_cloud.dart';
import 'harness.dart';

void main() {
  Future<void> signIn(AppHarness h, WidgetTester tester) async {
    await h.enter(tester, 'Phone number', '9876543210');
    await h.tap(tester, find.text('Send code'));
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.text('We sent a 6-digit code to +91 9876543210.'), findsOne);
    // Six digits verify by themselves.
    await h.enter(tester, '6-digit code', FakeCloud.validCode);
  }

  testWidgets('signing in on a new phone brings the rider\'s data back', (
    tester,
  ) async {
    final copy = (await tester.runAsync(ownerCloudCopy))!;
    final cloud = FakeCloud(copy: copy);
    final h = AppHarness();
    await h.launchFresh(tester, cloud: cloud);
    await h.tap(tester, find.text('Get started'));
    await signIn(h, tester);

    expect(cloud.sentTo, '+919876543210');
    expect(find.text('Welcome back! Your data is restored.'), findsOneWidget);
    expect(find.text('Measuring…'), findsOneWidget);
    expect(h.state.bike!.model, 'Hero Glamour');
    expect(h.state.refuelCount, 5);
    expect(cloud.uploads, isEmpty, reason: 'nothing new to save');
  });

  testWidgets('a new account: sign in, set up, and every change is saved '
      'to the account', (tester) async {
    final cloud = FakeCloud();
    final h = AppHarness();
    await h.launchFresh(tester, cloud: cloud);
    await h.tap(tester, find.text('Get started'));
    await signIn(h, tester);

    await h.aboutYou(tester);
    expect(find.text('Which bike do you ride?'), findsOneWidget);
    await h.pickBike(tester, 'Hero Glamour');
    await h.tap(tester, find.text('Start measuring'));
    await h.tap(tester, find.text('Skip')); // the tour
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    await tester.runAsync(h.state.cloudSaved);

    expect(cloud.copy!.refuels, 1);
    expect(find.text('Keep your data safe'), findsNothing, reason: 'signed in');

    await h.openSettings(tester);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.textContaining('Saved to your account'), findsOneWidget);
  });

  testWidgets('a wrong code says so and signs nobody in', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester, cloud: FakeCloud());
    await h.tap(tester, find.text('Get started'));
    await h.enter(tester, 'Phone number', '9876543210');
    await h.tap(tester, find.text('Send code'));
    await h.enter(tester, '6-digit code', '000000');

    expect(
      find.text('That code is not right. Check the SMS and try again.'),
      findsOneWidget,
    );
    expect(h.state.signedIn, isFalse);
  });

  testWidgets('a short number is caught before any SMS is sent', (
    tester,
  ) async {
    final cloud = FakeCloud();
    final h = AppHarness();
    await h.launchFresh(tester, cloud: cloud);
    await h.tap(tester, find.text('Get started'));
    await h.enter(tester, 'Phone number', '98765');
    await h.tap(tester, find.text('Send code'));

    expect(find.text('Enter your 10-digit mobile number.'), findsOneWidget);
    expect(cloud.sentTo, isNull);
  });

  testWidgets('Android reading the SMS signs in without typing the code', (
    tester,
  ) async {
    final cloud = FakeCloud()..autoVerify = true;
    final h = AppHarness();
    await h.launchFresh(tester, cloud: cloud);
    await h.tap(tester, find.text('Get started'));
    await h.enter(tester, 'Phone number', '9876543210');
    await h.tap(tester, find.text('Send code'));

    expect(find.text('What should we call you?'), findsOneWidget);
    expect(h.state.phoneNumber, '+919876543210');
  });

  testWidgets('the sign-in nudge appears once there is something to lose, '
      'and can be dismissed', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester, cloud: FakeCloud());
    await h.setUpGlamour(tester);
    expect(find.text('Keep your data safe'), findsNothing);

    await h.logRefuel(tester, amount: '200', price: 106);
    // One line at a time: the first-refuel milestone, then the nudge.
    expect(find.text('Milestone: First refuel'), findsOneWidget);
    expect(find.text('Keep your data safe'), findsNothing);
    await h.celebrateMilestones(tester);
    expect(find.text('Keep your data safe'), findsOneWidget);

    await h.tap(tester, find.byTooltip('Not now'));
    expect(find.text('Keep your data safe'), findsNothing);
    expect(h.state.showSignInNudge, isFalse);
  });

  testWidgets('phone and account differ: the rider chooses which to keep', (
    tester,
  ) async {
    final copy = (await tester.runAsync(ownerCloudCopy))!;
    final cloud = FakeCloud(copy: copy);
    final h = AppHarness();
    await h.launchWithOwnerData(tester, cloud: cloud);
    await tester.runAsync(
      () => h.state.addRefuel(
        RefuelEntry(
          id: 'new',
          date: DateTime(2026, 11, 20),
          amount: 100,
          pricePerLitre: 116,
        ),
      ),
    );
    await h.openSettings(tester);
    await h.tap(tester, find.text('Sign in'));
    await signIn(h, tester);

    expect(find.text('Which data should we keep?'), findsOneWidget);
    expect(find.textContaining('This phone has 6 refuels.'), findsOneWidget);
    expect(find.textContaining('Your account has 5'), findsOneWidget);
    await h.tap(tester, find.text("Use my account's"));

    expect(h.state.refuelCount, 5);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });
}
