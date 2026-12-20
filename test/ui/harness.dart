import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/app/app_state.dart';
import 'package:mera_bike/data/cloud_account.dart';
import 'package:mera_bike/data/database.dart';
import 'package:mera_bike/data/repository.dart';
import 'package:mera_bike/engine/engine.dart' show parseCityPrices;
import 'package:mera_bike/ui/app.dart';

import '../support/fake_bridge.dart';
import '../support/fake_community.dart';
import '../support/fake_notifier.dart';
import '../support/fixtures.dart';

/// The real app over an in-memory database, a fake Android bridge and
/// (optionally) a fake phone account.
class AppHarness {
  /// [sharing]: a build with a cloud, where riders can share their mileage
  /// and usage stats (off until they say yes).
  /// [pointers]: show the pointers at Home's buttons (v4.1.4); other tests
  /// start with them already seen.
  AppHarness({bool sharing = false, this.pointers = false})
    : community = FakeCommunity(isAvailable: sharing),
      usage = FakeUsageStats(isAvailable: sharing);

  final bool pointers;

  late AppDatabase db;
  late AppState state;
  final bridge = FakeBridge();
  final notifier = FakeNotifier();
  final FakeCommunity community;
  final FakeUsageStats usage;

  /// A new install: no bike, no refuels.
  Future<void> launchFresh(
    WidgetTester tester, {
    CloudAccount cloud = const NoCloud(),
    DateTime? today,
  }) => _launch(tester, ownerData: false, cloud: cloud, today: today);

  /// A rider with a Hero Glamour (1-bar checkpoints) and the owner's five
  /// refuels: one finished measurement (32.1 km/L, unusual for the
  /// placeholder Glamour range) and one in progress.
  Future<void> launchWithOwnerData(
    WidgetTester tester, {
    CloudAccount cloud = const NoCloud(),
    DateTime? today,
  }) => _launch(tester, ownerData: true, cloud: cloud, today: today);

  Future<void> _launch(
    WidgetTester tester, {
    required bool ownerData,
    required CloudAccount cloud,
    DateTime? today,
  }) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      final repo = MileageRepository(db);
      final catalog = loadCatalog();
      if (ownerData) await loadOwnerData(repo, catalog);
      if (!pointers) await repo.setSetting(SettingKeys.pointersSeen, 'yes');
      state = AppState(
        repo,
        catalog,
        bridge: bridge,
        cloud: cloud,
        notifier: notifier,
        community: community,
        usage: usage,
        prices: parseCityPrices(
          File('assets/fuel_prices.json').readAsStringSync(),
        ),
        clock: today == null ? null : () => today,
      );
      await state.load();
      state.watchAccount();
      await state.startSharing();
    });
    addTearDown(() => tester.runAsync(db.close));
    await tester.pumpWidget(MeraBikeApp(state: state, loading: false));
    await settle(tester);
  }

  /// Taps, lets the database write finish, then settles the UI.
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  /// Types into the field labelled [label].
  Future<void> enter(WidgetTester tester, String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await settle(tester);
  }

  /// Lets pending database work finish, then settles the UI.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  /// First run, skipping sign-in: a Hero Glamour, checkpoint at 1 bar.
  Future<void> setUpGlamour(WidgetTester tester) async {
    await tap(tester, find.text('Get started'));
    if (state.cloudAvailable) await tap(tester, find.text('Skip for now'));
    await aboutYou(tester);
    await pickBike(tester, 'Hero Glamour');
    await tap(tester, find.text('Start measuring'));
    // A new rider gets the tour once.
    await tap(tester, find.text('Skip'));
  }

  /// Celebrates each new milestone on Home: the blast, then "Nice".
  Future<void> celebrateMilestones(WidgetTester tester) async {
    while (find.text('Celebrate').evaluate().isNotEmpty) {
      await tap(tester, find.text('Celebrate'));
      await tap(tester, find.text('Nice'));
    }
  }

  /// "About you" (a name) and the logs question ("Not now"), at setup.
  Future<void> aboutYou(WidgetTester tester, {bool allowLogs = false}) async {
    await enter(tester, 'Your name', 'Ravi');
    await tap(tester, find.text('Next'));
    if (state.sharingAvailable) {
      await tap(tester, find.text(allowLogs ? 'Allow' : 'Not now'));
    }
  }

  /// Picks [model] in the bike picker: searched for, then tapped.
  Future<void> pickBike(WidgetTester tester, String model) async {
    await tap(tester, find.byKey(const Key('bike-model')));
    if (model != "My bike isn't listed") {
      await enter(tester, 'Search bikes', model);
    }
    await tap(tester, find.text(model).last);
  }

  /// Settings, from the gear on the tab in view (Home or Garage).
  Future<void> openSettings(WidgetTester tester) =>
      tap(tester, find.byTooltip('Settings'));

  /// Logs a refuel from the Log refuel button. [gauge] is what the rider
  /// reads, such as '1 bar' (see [gaugeReading]); [odometer] replaces the
  /// reading when given.
  Future<void> logRefuel(
    WidgetTester tester, {
    required String amount,
    String? gauge,
    int? odometer,
    double? price,
  }) async {
    await tap(tester, find.text('Log refuel').last);
    await enter(tester, 'Amount paid', amount);
    if (gauge != null) await tap(tester, gaugeReading(gauge));
    if (odometer != null) await enter(tester, 'Odometer', '$odometer');
    if (price != null) await enter(tester, 'Petrol price', '$price');
    await tap(tester, find.text('Save refuel'));
    // A refuel that can't start a measurement asks first.
    if (find.text('Save without').evaluate().isNotEmpty) {
      await tap(tester, find.text('Save without'));
    }
  }

  /// "My bike may need attention" on the owner's unusual first measurement.
  Future<void> acceptUnusual(WidgetTester tester) async {
    await tap(tester, find.text('History'));
    await tap(tester, find.text('My bike may need attention'));
  }
}

/// The accuracy scale, by what it tells a screen reader: "Accuracy: Good".
Finder accuracyScale(String start) => find.byWidgetPredicate(
  (w) => w is Semantics && (w.properties.label ?? '').startsWith(start),
);

/// The gauge picker's control for a reading: '1 bar', '3 bars',
/// 'Filled to full', 'Ran out' or "Didn't look".
Finder gaugeReading(String reading) => find.byKey(
  ValueKey(switch (reading) {
    'Filled to full' => 'gauge-full',
    'Ran out' => 'gauge-ran-out',
    "Didn't look" => 'gauge-skip',
    _ => 'gauge-${reading.split(' ').first}',
  }),
);

/// Engine words that riders should never have to learn. The bike's own
/// "drive chain" (Bike care) is a rider's word, not the engine's.
final _jargon = RegExp(
  r'\b(anchors?|(?<!drive )chains?|bands?|confidence|flagged|discarded|'
  r'broken|plausibility|uncertainty)\b',
  caseSensitive: false,
);

/// Fails if any text on screen uses engine jargon.
void expectPlainWords(WidgetTester tester, {required String screen}) {
  final texts = [
    for (final widget in tester.widgetList<Text>(find.byType(Text)))
      widget.data ?? widget.textSpan?.toPlainText() ?? '',
    for (final widget in tester.widgetList<RichText>(find.byType(RichText)))
      widget.text.toPlainText(),
  ];
  final offending = texts.where(_jargon.hasMatch).toSet();
  expect(offending, isEmpty, reason: 'jargon on $screen');
}

/// Fails if any input field on screen has no label.
void expectAllLabelled(WidgetTester tester, {required String screen}) {
  final fields = tester.widgetList<InputDecorator>(find.byType(InputDecorator));
  expect(fields, isNotEmpty, reason: screen);
  for (final field in fields) {
    expect(
      field.decoration.labelText,
      isNotNull,
      reason: 'unlabelled field on $screen',
    );
  }
}
