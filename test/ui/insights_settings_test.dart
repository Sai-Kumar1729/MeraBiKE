import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/fake_cloud.dart';

import 'package:mera_bike/ui/charts.dart';

import 'harness.dart';

void main() {
  final today = DateTime(2026, 11, 24);

  Future<void> scrollTo(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        300,
        scrollable: find.byType(Scrollable).first,
      );

  testWidgets('Insights: cost range, trend, spend and the fuel comparison', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Insights'));

    // ₹116 ÷ 35.21..29.51 km/L.
    expect(find.text('₹3.29–3.93'), findsOneWidget);
    // Spend is shown once, by month (no separate 30-day figure).
    expect(find.text('Spent on fuel, last 30 days'), findsNothing);
    expect(find.text('Average price you paid'), findsOneWidget);
    // The what-if needs a best result to compare with: not with only one.
    expect(find.textContaining('What if'), findsNothing);
    expectPlainWords(tester, screen: 'Insights, money');

    await scrollTo(tester, find.text('Nov 2026'));
    // The five fills (1–14 Nov).
    expect(find.textContaining('5 refuels'), findsOneWidget);
    expect(find.textContaining('1,208'), findsOneWidget);

    await scrollTo(tester, find.text('Mileage trend'));
    // 8.03 L measured is "very good": one number, with its range.
    await scrollTo(
      tester,
      find.textContaining('32.1 km/L (range 29.5–35.2 km/L) · 8.03 L · Done'),
    );
    // One result is too few to say how steady the mileage is.
    expect(find.textContaining('With three or more results'), findsOneWidget);

    // These fills have no fuel type.
    await scrollTo(tester, find.textContaining('Pick the fuel type'));
    expect(
      find.textContaining('Left out: 1 measurement without a fuel type.'),
      findsOneWidget,
    );
    expectPlainWords(tester, screen: 'Insights');
  });

  testWidgets('spend drills down: a month to its weeks, a week to its days '
      '(owner, v4.1.4)', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    await h.tap(tester, find.text('Insights'));
    final chart = find.byType(MonthColumns);
    await tester.ensureVisible(chart);
    expect(find.text('Tap a month to see its weeks.'), findsOneWidget);

    // November is the only (so the last) column.
    Future<void> tapColumn(int index, int of) async {
      final box = tester.getRect(chart);
      final slot = (box.width - 44) / of;
      await tester.tapAt(
        Offset(box.left + 44 + slot * (index + 0.5), box.center.dy),
      );
      await h.settle(tester);
    }

    await tapColumn(0, 1);
    expect(find.text('All months'), findsOneWidget);
    expect(find.text('Nov 2026'), findsOneWidget);
    expect(find.text('Tap a week to see its days.'), findsOneWidget);

    // The owner's refuels fall in a week; pick the busiest one.
    final weeks = weeklySpend(h.state.log, 2026, 11);
    final busiest = weeks.indexOf(
      weeks.reduce((a, b) => b.fills > a.fills ? b : a),
    );
    await tapColumn(busiest, weeks.length);
    expect(find.text('Each day of the week.'), findsOneWidget);
    final week = weeks[busiest];
    expect(find.text('${week.start.day}–${week.end.day} Nov'), findsOneWidget);

    // Back up the path.
    await h.tap(tester, find.text('All months'));
    expect(find.text('Tap a month to see its weeks.'), findsOneWidget);
    expectPlainWords(tester, screen: 'Insights drilled down');
  });

  testWidgets('Insights before any refuel: one calm empty state', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);
    await h.tap(tester, find.text('Insights'));

    expect(find.text('Your insights start here'), findsOneWidget);
    expect(find.text('Mileage trend'), findsNothing);
  });

  testWidgets('the share card shows the range and what it rests on, and '
      'goes to WhatsApp first', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Home'));
    await h.tap(tester, find.byTooltip('Share your mileage'));

    // Very good accuracy: one number, its range right under it.
    expect(find.text('32.1'), findsWidgets);
    expect(find.text('Range 29.5–35.2 km/L'), findsOneWidget);
    expect(find.text('Measured from 8.03 L of real fills'), findsOneWidget);
    expect(accuracyScale('Accuracy: Very good'), findsWidgets);
    expect(find.text('₹3.29–3.93 per km'), findsOneWidget);
    expect(find.text('Share on WhatsApp'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expectPlainWords(tester, screen: 'Share card');
  });

  testWidgets('reminders set in Settings show on Home when due', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.openSettings(tester);
    await h.tap(tester, find.text('Service, insurance and PUC'));

    await tester.enterText(
      find.widgetWithText(TextField, 'Service every').first,
      '3000',
    );
    expect(
      find.textContaining("You haven't logged a service yet"),
      findsOneWidget,
    );
    await h.tap(tester, find.text('Save reminders'));
    expect(find.text('service every 3,000 km'), findsOneWidget);

    await tester.runAsync(
      () => h.state.saveReminders(
        ReminderSettings(
          serviceEveryKm: 3000,
          insuranceExpiry: DateTime(2026, 12, 4),
        ),
      ),
    );
    await h.tap(tester, find.byTooltip('Back'));

    expect(find.text('Insurance'), findsOneWidget);
    expect(find.textContaining('Expires in 10 days'), findsOneWidget);
    // A service reminder can't count down yet; Home stays quiet about it.
    expect(find.text('Service'), findsNothing);
  });

  testWidgets('Settings in plain words: bike, refuel habit, account', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, cloud: FakeCloud());
    await h.openSettings(tester);

    expect(find.text('Hero Glamour'), findsOneWidget);
    expect(find.textContaining('usually refuel at 1 bar'), findsOneWidget);
    expect(find.text('Not signed in'), findsOneWidget);
    expectPlainWords(tester, screen: 'Settings');

    // Removed in v4.1.4 (owner): the tour and the tips explain the app.
    expect(find.text('How MeraBiKE works'), findsNothing);
  });

  testWidgets('changing the refuel habit in Settings', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.openSettings(tester);
    await h.tap(tester, find.text('Hero Glamour'));
    await h.tap(tester, find.text('I fill the tank full'));
    await h.tap(tester, find.text('Save'));

    expect(h.state.checkpointLevel, const AnchorLevel.full());
    expect(h.state.bike!.model, 'Hero Glamour');
    expect(find.textContaining('usually refuel at full tank'), findsOneWidget);
  });

  testWidgets('dark mode: chosen in Settings, kept, and back to the phone\'s '
      'setting', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.openSettings(tester);
    MaterialApp app() => tester.widget(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.system);

    await h.tap(tester, find.text('Dark'));
    expect(h.state.themeMode, ThemeMode.dark);
    expect(app().themeMode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Settings'))).brightness,
      Brightness.dark,
    );

    await h.tap(tester, find.text('Phone'));
    expect(h.state.themeMode, ThemeMode.system);
  });

  testWidgets('every input on every form has a label', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, cloud: FakeCloud());
    Future<void> back() => h.tap(tester, find.byTooltip('Back'));

    await h.tap(tester, find.text('Log refuel').last);
    await h.tap(tester, gaugeReading('1 bar'));
    await h.tap(tester, find.text('Price, fuel type and date'));
    expectAllLabelled(tester, screen: 'Log refuel');
    await back();

    await h.tap(tester, find.text('History'));
    await h.tap(tester, find.byTooltip('More').first);
    await h.tap(tester, find.text('Add a refuel I forgot'));
    expectAllLabelled(tester, screen: 'Add a refuel I forgot');
    await back();

    await h.tap(tester, find.text('Log a service'));
    expectAllLabelled(tester, screen: 'Log service');
    await back();

    await h.tap(tester, find.text('Garage'));
    await h.tap(tester, find.byTooltip('Edit bike details'));
    expectAllLabelled(tester, screen: 'Bike details');
    await tester.tapAt(const Offset(20, 20)); // closes the sheet
    await h.settle(tester);

    await h.tap(tester, find.text('Engine oil'));
    expectAllLabelled(tester, screen: 'Bike care');
    await back();

    await h.tap(tester, find.text('Home'));
    await h.openSettings(tester);
    await h.tap(tester, find.text('Hero Glamour'));
    expectAllLabelled(tester, screen: 'My bike');
    await back();

    await h.tap(tester, find.text('Service, insurance and PUC'));
    expectAllLabelled(tester, screen: 'Reminders');
    await back();

    await h.tap(tester, find.text('Advanced'));
    expectAllLabelled(tester, screen: 'Advanced');
    await back();

    await h.tap(tester, find.text('Sign in'));
    expectAllLabelled(tester, screen: 'Sign in');
  });

  testWidgets('a backup file can still be exported and imported', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: today);
    await h.openSettings(tester);
    await h.tap(tester, find.text('Advanced'));
    await h.tap(tester, find.text('Export'));

    expect(h.bridge.saved.keys.single, startsWith('merabike-backup-'));
    final file = h.bridge.saved.values.single;

    await tester.runAsync(() => h.state.deleteEntry(h.state.log.last.id));
    await h.settle(tester);
    expect(h.state.log, hasLength(4));

    h.bridge.fileToOpen = file;
    await h.tap(tester, find.text('Import'));
    await h.tap(tester, find.text('Replace'));
    expect(h.state.log, hasLength(5));
    expect(find.text('Backup imported'), findsOneWidget);
  });

  testWidgets('Settings: About you edits the name and city; feedback is sent '
      'with the name, bike and version; the logs switch (v4.1.4)', (
    tester,
  ) async {
    final h = AppHarness(sharing: true);
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    await h.openSettings(tester);

    await h.tap(tester, find.text('About you'));
    await h.enter(tester, 'Your name', 'Sai');
    await h.tap(tester, find.byType(DropdownButtonFormField<String>));
    await h.tap(tester, find.text('Chennai').last);
    await h.tap(tester, find.text('Save'));
    expect(h.state.riderName, 'Sai');
    expect(h.state.city, 'Chennai');
    expect(find.text('Sai · Chennai'), findsOneWidget);

    await h.tap(tester, find.text('Send feedback'));
    await h.tap(tester, find.text('Send'));
    expect(find.text('Write a few words'), findsOneWidget);
    await h.enter(tester, 'Your feedback', 'Love the range idea');
    await h.tap(tester, find.text('Send'));
    expect(h.community.feedback.single['text'], 'Love the range idea');
    expect(h.community.feedback.single['name'], 'Sai');
    expect(h.community.feedback.single['model'], 'Hero Glamour');
    expect(find.text('Thank you! Your feedback is on its way.'), findsOne);

    await h.tap(tester, find.text('Sharing and privacy'));
    await h.tap(tester, find.byKey(const Key('share-logs')));
    expect(h.state.sharesLogs, isTrue);
    await tester.runAsync(h.state.logsShared);
    expect(h.community.logs!['city'], 'Chennai');
    expect(h.community.logs!['refuels'], 5);
  });

  testWidgets('without a cloud there is no feedback box', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester);
    await h.openSettings(tester);
    expect(find.text('Send feedback'), findsNothing);
    expect(find.text('About you'), findsOneWidget);
  });
}
