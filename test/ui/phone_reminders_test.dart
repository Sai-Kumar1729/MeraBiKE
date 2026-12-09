import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

void main() {
  final today = DateTime(2026, 11, 24);

  testWidgets('a bike-care screen offers the maker\'s schedule and what many '
      'riders do', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Engine oil'));

    expect(find.text("Hero's schedule"), findsOneWidget);
    expect(find.text('Every 6,000 km or 180 days'), findsWidgets);
    expect(find.textContaining("Hero's maintenance schedule"), findsOneWidget);
    expect(find.text('What many riders do'), findsOneWidget);
    expect(find.text('Every 3,000 km or 180 days'), findsOneWidget);
    expectPlainWords(tester, screen: 'Bike care, engine oil');

    await h.tap(tester, find.text('What many riders do'));
    expect(find.widgetWithText(TextField, '3000'), findsOneWidget);
    await h.tap(tester, find.text('Save reminder'));
    expect(
      h.state.careIntervals[CareItem.engineOil],
      const CareInterval(everyKm: 3000, everyDays: 180),
    );
  });

  testWidgets('a chain lube on Hero\'s 2,000 km: the riders\' habit is '
      'offered beside it', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.text('Drive chain lube'));
    expect(find.text('Every 2,000 km'), findsWidgets);
    expect(find.text('Every 500 km or 30 days'), findsOneWidget);
    expectPlainWords(tester, screen: 'Bike care, drive chain');
  });

  testWidgets('reminders reach the phone, in plain words; permission is '
      'asked once, after the rider sets one', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    // The owner's five refuels are all in November: the report is planned.
    expect(h.notifier.scheduled.map((n) => n.title), [
      'Your November report is ready',
    ]);
    expect(h.notifier.scheduled.single.at, DateTime(2026, 12, 1, 10));
    expect(h.notifier.asked, 0, reason: 'never at launch');

    await h.openSettings(tester);
    await h.tap(tester, find.text('Service, insurance and PUC'));
    await h.tap(tester, find.text('Save reminders'));
    expect(h.notifier.asked, 1);

    await tester.runAsync(
      () => h.state.saveReminders(
        ReminderSettings(insuranceExpiry: DateTime(2027, 1, 20)),
      ),
    );
    await h.settle(tester);
    final titles = h.notifier.scheduled.map((n) => n.title).toList();
    expect(titles, [
      'Your November report is ready',
      'Insurance ends in 15 days',
      'Insurance ends today',
    ]);
    expect(
      h.notifier.scheduled[1].body,
      'Renew the insurance for your Hero Glamour in time.',
    );

    // Saving again doesn't ask again.
    await h.tap(tester, find.text('Service, insurance and PUC'));
    await h.tap(tester, find.text('Save reminders'));
    expect(h.notifier.asked, 1);
  });

  testWidgets('"Remind me on my phone" can be switched off and on', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.openSettings(tester);
    final toggle = find.widgetWithText(SwitchListTile, 'Remind me on my phone');
    expect(toggle, findsOneWidget);
    // Not asked yet: a calm offer, no warning.
    expect(find.textContaining('off for MeraBiKE'), findsNothing);
    expectPlainWords(tester, screen: 'Settings');

    await h.tap(tester, toggle);
    expect(h.state.phoneRemindersOn, isFalse);
    expect(h.notifier.scheduled, isEmpty);
    expect(find.textContaining('reminders show only inside the app'), findsOne);
    expect(find.text('Allow notifications'), findsNothing);

    // On again: Android asks, and the rider allows.
    await h.tap(tester, toggle);
    expect(h.state.phoneRemindersOn, isTrue);
    expect(h.notifier.asked, 1);
    expect(h.notifier.scheduled, isNotEmpty);
    expect(find.text('Allow notifications'), findsNothing);
  });

  testWidgets('a rider who declines is pointed to the phone\'s settings, '
      'not asked again', (tester) async {
    final h = AppHarness();
    h.notifier.grants = false;
    await h.launchWithOwnerData(tester, today: today);
    await h.openSettings(tester);

    await h.tap(tester, find.text('Allow notifications'));
    expect(h.notifier.asked, 1);
    expect(
      find.text("Notifications are off for MeraBiKE in your phone's settings."),
      findsOneWidget,
    );
    await h.tap(tester, find.text('Open phone settings'));
    expect(h.notifier.settingsOpened, 1);
    expect(h.notifier.asked, 1);
  });

  testWidgets('the home-screen widget shows the range in its accuracy colour '
      'until one number can be trusted', (tester) async {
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

    expect(h.bridge.widget, (
      '40.6–54.9 km/L',
      'Accuracy: Good · log more for one number',
    ));
    // Mint, for "good".
    expect(h.bridge.widgetColor, 0xFF62C29A);
  });
}
