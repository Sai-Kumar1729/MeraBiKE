import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/engine/engine.dart';

void main() {
  test('assets/bikes.json: the commuter list, all making valid bikes, each '
      'with its engine size and the source of its range', () {
    final models = parseBikeCatalog(
      File('assets/bikes.json').readAsStringSync(),
    );
    expect(models.length, greaterThanOrEqualTo(27));
    // Every model has its engine size: it picks one of the two pictures
    // (v4.1.5). Only the 160s are 150 cc or more; the Pulsar 150 (149.5 cc)
    // and FZ-S (149 cc) count as below.
    for (final m in models) {
      expect(m.cc, isNotNull, reason: m.model);
      expect(m.cc, inInclusiveRange(90, 200), reason: m.model);
    }
    expect(
      [
        for (final m in models)
          if (m.engineSize == EngineSize.from150) m.model,
      ],
      ['Honda Unicorn', 'Honda SP 160'],
    );
    expect(
      {for (final m in models) m.maker},
      {'Hero', 'Honda', 'Bajaj', 'TVS', 'Yamaha'},
    );
    expect({for (final m in models) m.model}, hasLength(models.length));
    expect(models.map((m) => m.model), contains('Hero Glamour'));
    for (final model in models) {
      expect(model.toBike, returnsNormally, reason: model.model);
    }
  });

  test('a listed model carries its maker\'s care schedule with its source, '
      'or none where the schedule wasn\'t read; only Honda\'s two are not '
      'from the manual', () {
    final models = parseBikeCatalog(
      File('assets/bikes.json').readAsStringSync(),
    );
    final unread = {
      for (final m in models)
        if (m.care.isEmpty) m.model,
    };
    expect(unread, {
      'Hero Passion Plus', 'Hero Glamour X 125', 'Honda Shine 100', //
      'Honda Shine 100 DX', 'Honda Livo', 'Honda Unicorn', 'Honda SP 160',
      'Bajaj Platina 110', 'Yamaha FZ-S Fi',
    });
    for (final model in models.where((m) => m.care.isNotEmpty)) {
      expect(model.careSource, isNotNull, reason: model.model);
      expect(model.care.values.every((i) => !i.isOff), isTrue);
      expect(model.careFromManual, model.maker != 'Honda', reason: model.model);
    }
    for (final model in models.where((m) => m.care.isEmpty)) {
      expect(model.careSource, isNull, reason: model.model);
    }
    BikeModel named(String name) => models.firstWhere((m) => m.model == name);
    expect(
      named('Hero Splendor Plus').care[CareItem.engineOil],
      const CareInterval(everyKm: 6000, everyDays: 180),
    );
    expect(
      named('Bajaj Platina 100').care[CareItem.engineOil],
      const CareInterval(everyKm: 10000, everyDays: 240),
    );
    expect(
      named('TVS Radeon').care[CareItem.tyres],
      const CareInterval(everyDays: 7),
    );
    expect(named('Hero Glamour').maker, 'Hero');

    // The maker's schedule wins; items it leaves out keep the typical ones.
    final start = careDefaults(named('Hero Glamour').care);
    expect(start[CareItem.chainLube], const CareInterval(everyKm: 2000));
    expect(start[CareItem.tyres], defaultCareIntervals[CareItem.tyres]);
    expect(careDefaults(const {}), defaultCareIntervals);
  });

  test('a care schedule skips unknown items and can be absent', () {
    final models = parseBikeCatalog('''
{"models": [
  {"model": "A", "tankLitres": 10, "gaugeBars": 4, "expectedKmplMin": 40,
   "expectedKmplMax": 60, "verified": false,
   "care": {"engineOil": {"km": 4000}, "sparkPlug": {"km": 8000}}},
  {"model": "B", "tankLitres": 10, "gaugeBars": 4, "expectedKmplMin": 40,
   "expectedKmplMax": 60, "verified": false}
]}''');
    expect(models[0].care, {
      CareItem.engineOil: const CareInterval(everyKm: 4000),
    });
    expect(models[1].care, isEmpty);
    expect(models[1].careFromManual, isFalse);
  });

  test('Bike setup overrides tank, bars and U', () {
    const model = BikeModel(
      model: 'Hero Glamour',
      tankLitres: 10,
      gaugeBars: 5,
      expectedKmplMin: 40,
      expectedKmplMax: 65,
      verified: false,
    );
    final bike = model.toBike(
      tankLitres: 10.5,
      gaugeBars: 6,
      prefillUncertaintyLitres: 0.8,
    );
    expect(bike.tankLitres, 10.5);
    expect(bike.gaugeBars, 6);
    expect(bike.prefillUncertaintyLitres, 0.8);
    expect(bike.fullUncertaintyLitres, 0.15);
    expect(bike.expectedKmplMin, 40);
    expect(bike.expectedKmplMax, 65);
  });

  test('a stored bike follows the catalog\'s current range; an unlisted '
      'one keeps its own', () {
    final models = parseBikeCatalog(
      File('assets/bikes.json').readAsStringSync(),
    );
    final glamour = models.firstWhere((m) => m.model == 'Hero Glamour');
    // Set up before the fences came from claimed mileage (v4.1.2).
    final stored = glamour.toBike().withExpectedKmpl(40, 65);
    final now = withCatalogModel(stored, models);
    expect(
      (now.expectedKmplMin, now.expectedKmplMax),
      (glamour.expectedKmplMin, glamour.expectedKmplMax),
    );
    expect(now.tankLitres, stored.tankLitres);
    expect(now.gaugeBars, stored.gaugeBars);

    final unlisted = Bike(
      model: 'Royal Enfield Hunter 350',
      tankLitres: 13,
      gaugeBars: 4,
      expectedKmplMin: 25,
      expectedKmplMax: 90,
    );
    final kept = withCatalogModel(unlisted, models);
    expect((kept.expectedKmplMin, kept.expectedKmplMax), (25, 90));
  });

  test('engine size: from the cc, 150 and up is the bigger picture; '
      'unknown counts as a commuter', () {
    String catalogWith(String cc) =>
        '{"models": [{"model": "X", "tankLitres": 10, "gaugeBars": 4, '
        '"expectedKmplMin": 40, "expectedKmplMax": 70, "verified": false'
        '$cc}]}';
    expect(parseBikeCatalog(catalogWith('')).single.cc, isNull);
    expect(
      parseBikeCatalog(catalogWith('')).single.engineSize,
      EngineSize.below150,
    );
    expect(
      parseBikeCatalog(catalogWith(', "cc": 149.5')).single.engineSize,
      EngineSize.below150,
    );
    expect(
      parseBikeCatalog(catalogWith(', "cc": 150')).single.engineSize,
      EngineSize.from150,
    );
    expect(
      () => parseBikeCatalog(catalogWith(', "cc": "125"')),
      throwsFormatException,
    );
  });

  test('a malformed catalog throws FormatException', () {
    expect(() => parseBikeCatalog('[]'), throwsFormatException);
    expect(
      () => parseBikeCatalog('{"models": [{"model": "X", "tankLitres": 10}]}'),
      throwsFormatException,
    );
  });
}
