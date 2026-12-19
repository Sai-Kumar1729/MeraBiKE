// Renders every catalog model's drawing to one sheet for visual review.
// Not part of `flutter test`: run it on its own, with --update-goldens:
//
//   flutter test tool/screenshots/bike_art_test.dart --update-goldens
//
// The image goes to build/screenshots/after/bike_art.png (not in git).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mera_bike/engine/engine.dart';
import 'package:mera_bike/ui/bike_art.dart';
import 'package:mera_bike/ui/theme/tokens.dart';

Future<void> _loadFont() async {
  final loader = FontLoader('Roboto')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File(
            'D:/dev/flutter/bin/cache/artifacts/material_fonts/roboto-regular.ttf',
          ).readAsBytesSync(),
        ),
      ),
    );
  await loader.load();
}

void main() {
  setUpAll(_loadFont);

  testWidgets('every bike drawing', (tester) async {
    final models = parseBikeCatalog(
      File('assets/bikes.json').readAsStringSync(),
    );
    const cell = Size(260, 190);
    const columns = 4;
    final rows = (models.length / columns).ceil();
    tester.view.physicalSize = Size(cell.width * columns, cell.height * rows);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          textTheme: const TextTheme().apply(fontFamily: 'Roboto'),
        ),
        home: ColoredBox(
          color: Palette.clusterTop,
          child: Wrap(
            children: [
              for (final m in models)
                SizedBox.fromSize(
                  size: cell,
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      BikeArt(width: 220, look: m.look),
                      Text(
                        m.model,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../build/screenshots/after/bike_art.png'),
    );
  });

  testWidgets('a few drawings, large', (tester) async {
    final models = {
      for (final m in parseBikeCatalog(
        File('assets/bikes.json').readAsStringSync(),
      ))
        m.model: m,
    };
    const picks = [
      'Hero Splendor Plus', 'Hero Glamour', 'Hero Xtreme 125R', //
      'Bajaj Pulsar 150', 'Honda Unicorn', 'Bajaj CT 110X',
      'Bajaj Pulsar N125', 'Honda SP 125',
    ];
    tester.view.physicalSize = const Size(1000, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ColoredBox(
        color: Palette.clusterTop,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Wrap(
            children: [
              for (final name in picks)
                SizedBox(
                  width: 500,
                  height: 310,
                  child: Center(
                    child: BikeArt(width: 470, look: models[name]!.look),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Wrap),
      matchesGoldenFile('../../build/screenshots/after/bike_art_large.png'),
    );
  });

  testWidgets('close up, and badges as a phone shows them', (tester) async {
    final models = {
      for (final m in parseBikeCatalog(
        File('assets/bikes.json').readAsStringSync(),
      ))
        m.model: m,
    };
    // A phone at about 2.75 pixels per point: Home's 92-point badge.
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ColoredBox(
        color: const Color(0xFFF4F6F5),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(
            children: [
              ColoredBox(
                color: Palette.clusterTop,
                child: SizedBox(
                  width: 1000,
                  height: 580,
                  child: Center(
                    child: BikeArt(
                      width: 960,
                      look: models['Hero Glamour']!.look,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 16,
                children: [
                  for (final name in [
                    'Hero Glamour', 'Hero Splendor Plus', 'TVS Radeon', //
                    'Bajaj Pulsar N125',
                  ])
                    BikeBadge(look: models[name]!.look, width: 92 * 2.75),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Column),
      matchesGoldenFile('../../build/screenshots/after/bike_art_close.png'),
    );
  });
}
