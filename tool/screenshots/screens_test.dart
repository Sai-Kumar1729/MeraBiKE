// Renders the main screens to PNG files for visual review, with real fonts
// and shadows. Not part of `flutter test`: run it on its own, with
// --update-goldens so the images are written:
//
//   flutter test tool/screenshots/screens_test.dart --update-goldens
//
// Images go to build/screenshots/after/ (not in git).
import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';
import 'package:mera_bike/ui/app.dart';
import 'package:mera_bike/ui/charts.dart';
import 'package:mera_bike/ui/confetti.dart';
import 'package:mera_bike/ui/home_screen.dart';

import '../../test/ui/harness.dart';

const _flutterFonts = 'D:/dev/flutter/bin/cache/artifacts/material_fonts';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final file in files) {
      final bytes = File(file).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await family('Roboto', [
    for (final w in ['regular', 'medium', 'bold', 'light'])
      '$_flutterFonts/roboto-$w.ttf',
  ]);
  await family('MaterialIcons', ['$_flutterFonts/materialicons-regular.otf']);
  await family('Barlow', [
    for (final w in ['Medium', 'SemiBold', 'Bold'])
      'assets/fonts/BarlowSemiCondensed-$w.ttf',
  ]);
}

Future<void> _shot(WidgetTester tester, String name) async {
  // Pictures decode outside the test clock: wait for them, or the first
  // screen that shows one is captured without it.
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../../build/screenshots/after/$name.png'),
  );
}

/// Scrolls the screen in view by [pixels] (up when positive).
Future<void> _scroll(WidgetTester tester, AppHarness h, double pixels) async {
  final scrollable = find.byType(Scrollable).hitTestable().first;
  await tester.drag(scrollable, Offset(0, -pixels));
  await h.settle(tester);
}

void main() {
  setUpAll(_loadFonts);
  final today = DateTime(2026, 11, 24);

  Future<AppHarness> phone(
    WidgetTester tester, {
    bool owner = true,
    DateTime? on,
    bool pointers = false,
    bool sharing = false,
  }) async {
    debugDisableShadows = false;
    final h = AppHarness(pointers: pointers, sharing: sharing);
    if (owner) {
      await h.launchWithOwnerData(tester, today: on ?? today);
    } else {
      await h.launchFresh(tester, today: on ?? today);
    }
    tester.view.physicalSize = const Size(784, 1700);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await h.settle(tester);
    return h;
  }

  Future<void> dark(WidgetTester tester, AppHarness h) async {
    await tester.runAsync(() => h.state.setThemeMode(ThemeMode.dark));
    await h.settle(tester);
  }

  // The test binding checks that shadows are switched back off.
  Future<void> done() async => debugDisableShadows = true;

  testWidgets('first run', (tester) async {
    final h = await phone(tester, owner: false, sharing: true);
    await _shot(tester, '01-welcome');
    await h.tap(tester, find.text('Get started'));
    await _shot(tester, '38-about-you');
    await h.enter(tester, 'Your name', 'Ravi');
    await h.tap(tester, find.text('Next'));
    if (h.state.sharingAvailable) {
      await _shot(tester, '39-allow-logs');
      await h.tap(tester, find.text('Allow'));
    }
    await _shot(tester, '02-your-bike');
    await h.tap(tester, find.byKey(const Key('bike-model')));
    await _shot(tester, '35-bike-picker');
    await h.tap(tester, find.text('Hero Glamour').last);
    await _shot(tester, '36-your-bike-picked');
    // An unlisted bike asks its engine size: the bigger bike's picture.
    await h.tap(tester, find.byKey(const Key('bike-model')));
    await h.tap(tester, find.text("My bike isn't listed"));
    await h.tap(tester, find.text('150 cc or more'));
    await _scroll(tester, h, -1500);
    await _shot(tester, '53-your-bike-unlisted');
    await h.tap(tester, find.byKey(const Key('bike-model')));
    await h.tap(tester, find.text('Hero Glamour').last);
    await h.tap(tester, find.text('Start measuring'));
    for (var page = 1; page <= 4; page++) {
      await _shot(tester, '${27 + page}-tour-$page');
      await h.tap(tester, find.text(page < 4 ? 'Next' : 'Start logging'));
    }
    await _shot(tester, '03-home-empty');
    await done();
  });

  testWidgets('everyday', (tester) async {
    final h = await phone(tester);
    await _shot(tester, '04-home-measuring');
    await h.tap(tester, find.text('Log refuel').last);
    await _shot(tester, '05-log-refuel');
    await h.tap(tester, find.text('₹200'));
    await h.tap(tester, gaugeReading('1 bar'));
    await _shot(tester, '06-log-refuel-checkpoint');
    await h.tap(tester, find.byTooltip('Back'));
    await h.acceptUnusual(tester);
    await _shot(tester, '07-history');
    await h.tap(tester, find.text('Insights'));
    await _shot(tester, '08-insights');
    await _scroll(tester, h, 650);
    await _shot(tester, '09-insights-trend');
    await h.tap(tester, find.text('Garage'));
    await _shot(tester, '10-garage');
    await h.tap(tester, find.byTooltip('Edit bike details'));
    await _shot(tester, '37-bike-details');
    await tester.tapAt(const Offset(20, 20));
    await h.settle(tester);
    await h.tap(tester, find.text('Engine oil'));
    await _shot(tester, '11-care-oil');
    await _scroll(tester, h, 700);
    await _shot(tester, '27-care-oil-schedules');
    await h.tap(tester, find.byTooltip('Back'));
    await _scroll(tester, h, 500);
    await _shot(tester, '12-garage-lower');
    await h.tap(tester, find.text('Home'));
    await h.openSettings(tester);
    await _shot(tester, '13-settings');
    await h.tap(tester, find.byTooltip('Back'));
    await _shot(tester, '14-home-result');
    await h.tap(tester, find.byTooltip('Share your mileage'));
    await _shot(tester, '15-share');
    await done();
  });

  testWidgets('reveal', (tester) async {
    final h = await phone(tester, owner: false);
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
    await _shot(tester, '16-reveal');
    await _scroll(tester, h, 600);
    await _shot(tester, '24-reveal-lower');
    await h.tap(tester, find.text('Done'));
    await _shot(tester, '25-home-range');
    await h.tap(tester, find.byTooltip('Share your mileage'));
    await _shot(tester, '26-share-range');
    await done();
  });

  testWidgets('monthly report', (tester) async {
    final h = await phone(tester, on: DateTime(2026, 12, 3));
    await _shot(tester, '17-home-report-line');
    await h.tap(tester, find.text('Your November 2026 report'));
    await _shot(tester, '18-month-report');
    await done();
  });

  testWidgets('dark', (tester) async {
    final h = await phone(tester);
    await h.acceptUnusual(tester);
    await dark(tester, h);
    await h.tap(tester, find.text('Home'));
    await _shot(tester, '19-dark-home');
    await h.tap(tester, find.text('Insights'));
    await _scroll(tester, h, 650);
    await _shot(tester, '20-dark-insights-trend');
    await h.tap(tester, find.text('Garage'));
    await _shot(tester, '21-dark-garage');
    await h.tap(tester, find.text('Home'));
    await h.tap(tester, find.text('Log refuel').last);
    await h.tap(tester, gaugeReading('1 bar'));
    await _shot(tester, '22-dark-log-refuel');
    await done();
  });

  testWidgets('sharing and rankings', (tester) async {
    debugDisableShadows = false;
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
        model: 'Hero HF Deluxe',
        riders: 7,
        averageLow: 55.8,
        averageHigh: 66.0,
        averageKmpl: 60.6,
      ),
      ModelStats(
        model: 'Hero Glamour',
        riders: 4,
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
    tester.view.physicalSize = const Size(784, 1700);
    tester.view.devicePixelRatio = 2;
    await h.acceptUnusual(tester);
    await h.tap(tester, find.text('Home'));
    await h.celebrateMilestones(tester);
    await _scroll(tester, h, 500);
    await _shot(tester, '32-home-sharing-offer');
    await h.tap(tester, find.text('How does your bike compare?'));
    await h.tap(tester, find.text('Share my mileage'));
    await _shot(tester, '33-sharing');
    await h.tap(tester, find.byTooltip('Back'));
    await h.tap(tester, find.text('Insights'));
    await tester.scrollUntilVisible(
      find.text('Bike rankings'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
    await h.settle(tester);
    await h.tap(tester, find.text('Bike rankings'));
    await _shot(tester, '34-rankings');
    await done();
  });

  testWidgets('dark reveal', (tester) async {
    final h = await phone(tester, owner: false);
    await h.setUpGlamour(tester);
    await dark(tester, h);
    await h.logRefuel(
      tester,
      amount: '200',
      gauge: '1 bar',
      odometer: 12000,
      price: 106,
    );
    await h.logRefuel(tester, amount: '300');
    await h.logRefuel(tester, amount: '150', gauge: '1 bar', odometer: 12220);
    await _shot(tester, '23-dark-reveal');
    await done();
  });

  testWidgets('v4.1.4', (tester) async {
    final h = await phone(tester, pointers: true, sharing: true);
    await _shot(tester, '40-pointer-log-refuel');
    await h.tap(tester, find.text('Next'));
    await _shot(tester, '41-pointer-odometer');
    await h.tap(tester, find.text('Next'));
    await _shot(tester, '42-pointer-garage');
    await h.tap(tester, find.text('Got it'));
    await _scroll(tester, h, 400);
    await _shot(tester, '43-home-tiles');
    await h.tap(tester, find.byKey(const Key('tile-price')));
    await _shot(tester, '44-price-dialog');
    await h.tap(tester, find.text('Cancel'));
    await h.tap(tester, find.byKey(const Key('tile-odometer')));
    await _shot(tester, '45-update-odometer');
    await h.tap(tester, find.byTooltip('Back'));
    await h.tap(tester, find.text('History'));
    await tester.pump(const Duration(milliseconds: 1200));
    await _shot(tester, '46-history-feeding');
    await h.settle(tester);
    await _scroll(tester, h, 700);
    await _shot(tester, '47-history-lower');
    await h.tap(tester, find.text('Insights'));
    await tester.scrollUntilVisible(
      find.text('Tap a month to see its weeks.'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    final columns = find.byType(MonthColumns);
    await tester.ensureVisible(columns);
    await h.settle(tester);
    await _shot(tester, '48-insights-months');
    final box = tester.getRect(columns);
    await tester.tapAt(box.center);
    await h.settle(tester);
    await _shot(tester, '49-insights-weeks');
    await h.tap(tester, find.text('Home'));
    final milestone = h.state.milestoneList.firstWhere((m) => m.achieved);
    unawaited(celebrate(tester.element(find.byType(HomeScreen)), milestone));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await _shot(tester, '50-milestone-blast');
    await h.settle(tester);
    await h.tap(tester, find.text('Nice'));
    await _scroll(tester, h, -1500);
    await h.openSettings(tester);
    await tester.scrollUntilVisible(
      find.text('Send feedback'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    // Built is not on screen: bring it into view, or the tap misses.
    await tester.ensureVisible(find.text('Send feedback'));
    await h.settle(tester);
    await h.tap(tester, find.text('Send feedback'));
    await _shot(tester, '51-feedback');
    // The loading screen, as at launch.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MeraBikeApp(state: h.state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await _shot(tester, '52-loading');
    await tester.pump(const Duration(seconds: 1));
    await h.settle(tester);
    await done();
  });
}
