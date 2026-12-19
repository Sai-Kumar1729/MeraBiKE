import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

import 'harness.dart';

/// v4.1.2: one place per fact (owner, Dec 2026), the next-step tip (idea C)
/// and litres from the pump (idea E).
void main() {
  testWidgets('Home shows one line at a time, the most important first', (
    tester,
  ) async {
    final h = AppHarness();
    // Early December: November's report is on offer, and the owner's first
    // measurement is unusual.
    await h.launchWithOwnerData(tester, today: DateTime(2026, 12, 3));
    expect(find.text('Your November 2026 report'), findsOneWidget);
    expect(find.text('One measurement looks unusual'), findsNothing);
    expect(find.textContaining('Range left'), findsNothing);

    await h.tap(tester, find.text('Your November 2026 report'));
    await h.tap(tester, find.text('Got it'));
    expect(find.text('One measurement looks unusual'), findsOneWidget);
    expect(find.textContaining('Range left'), findsNothing);
  });

  testWidgets('money is not on Home; Insights shows spend once, by month', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    expect(find.text('This month'), findsNothing);
    expect(find.text('Fuel cost'), findsNothing);
    expect(find.textContaining('per km'), findsNothing);

    await h.tap(tester, find.text('Insights'));
    expect(find.text('Spent on fuel, last 30 days'), findsNothing);
    expect(find.text('Fuel cost per km'), findsOneWidget);
    expect(find.text('Spend by month'), findsOneWidget);
  });

  testWidgets('the tip shows only while a full tank would sharpen the '
      'number', (tester) async {
    final h = AppHarness();
    await h.launchFresh(tester);
    await h.setUpGlamour(tester);
    // 3 L at 1 bar: Rough if the next reading is at 1 bar again, Good if
    // it's a full tank.
    await h.logRefuel(
      tester,
      amount: '318',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    // The milestones come first, one line at a time.
    while (find.text('Nice').evaluate().isNotEmpty) {
      await h.tap(tester, find.text('Nice'));
    }
    expect(find.text('Tip: fill to the top next time'), findsOneWidget);
    expect(find.textContaining('Range left'), findsNothing);
    expectPlainWords(tester, screen: 'Home with a tip');

    // 6 more litres: Very good at 1 bar already, so no tip.
    await h.logRefuel(tester, amount: '636');
    expect(find.text('Tip: fill to the top next time'), findsNothing);
    expect(find.textContaining('Range left'), findsOneWidget);
  });

  testWidgets('litres from the pump: optional, saved, and the price follows', (
    tester,
  ) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    await h.tap(tester, find.text('Log refuel').last);
    await h.tap(tester, find.text('₹200'));
    await h.tap(tester, find.text('Price, fuel type and date'));

    final pump = find.byKey(const ValueKey('pump-litres'));
    await tester.ensureVisible(pump);
    expect(find.text('Litres from the pump'), findsOneWidget);
    await tester.enterText(pump, '1.88');
    await tester.pumpAndSettle();
    // ₹200 ÷ 1.88 L.
    expect(find.widgetWithText(TextField, '106.38'), findsOneWidget);
    expect(find.text('1.88 L, from the pump'), findsOneWidget);
    expectAllLabelled(tester, screen: 'Log refuel with pump litres');
    expectPlainWords(tester, screen: 'Log refuel with pump litres');

    await h.tap(tester, find.text('Save refuel'));
    final saved = h.state.log.last as RefuelEntry;
    expect(saved.pumpLitres, 1.88);
    expect(saved.litres, 1.88);
    expect(saved.pricePerLitre, 106.38);

    // Editing shows them again.
    await h.tap(tester, find.text('History'));
    await h.tap(tester, find.textContaining('₹200').first);
    expect(find.textContaining('1.88 L'), findsWidgets);
  });

  testWidgets('without pump litres nothing changes', (tester) async {
    final h = AppHarness();
    await h.launchWithOwnerData(tester, today: DateTime(2026, 11, 20));
    await h.logRefuel(tester, amount: '232');
    final saved = h.state.log.last as RefuelEntry;
    expect(saved.pumpLitres, isNull);
    expect(saved.litres, 2);
  });
}
