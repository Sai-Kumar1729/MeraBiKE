// Renders the main screens to PNG files for visual review, with real fonts
// and shadows. Not part of `flutter test`: run it on its own, with
// --update-goldens so the images are written:
//
//   flutter test tool/screenshots/screens_test.dart --update-goldens
//
// Images go to build/screenshots/after/ (not in git).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';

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
  }) async {
    debugDisableShadows = false;
    final h = AppHarness();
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
    final h = await phone(tester, owner: false);
    await _shot(tester, '01-welcome');
    await h.tap(tester, find.text('Get started'));
    await _shot(tester, '02-your-bike');
    await h.tap(tester, find.byKey(const Key('bike-model')));
    await _shot(tester, '35-bike-picker');
    await h.tap(tester, find.text('Hero Glamour').last);
    await _shot(tester, '36-your-bike-picked');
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
}
