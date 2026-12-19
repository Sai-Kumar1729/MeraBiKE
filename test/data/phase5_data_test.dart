import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:mera_bike/app/app_state.dart';
import 'package:mera_bike/data/backup.dart';
import 'package:mera_bike/data/cloud_account.dart';
import 'package:mera_bike/data/database.dart';
import 'package:mera_bike/data/repository.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/backup_fixture.dart';
import '../support/fake_cloud.dart';
import '../support/fixtures.dart';

/// The Phase 3–4 (schema 2) tables, as an installed app has them.
const _schema2 = '''
CREATE TABLE "bike_profiles" ("id" INTEGER NOT NULL, "model" TEXT NOT NULL,
  "tank_litres" REAL NOT NULL, "gauge_bars" INTEGER NOT NULL,
  "expected_kmpl_min" REAL NOT NULL, "expected_kmpl_max" REAL NOT NULL,
  "prefill_uncertainty_litres" REAL NOT NULL,
  "full_uncertainty_litres" REAL NOT NULL, "odometer_digits" INTEGER NOT NULL,
  PRIMARY KEY ("id"));
CREATE TABLE "log_entries" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
  "position" INTEGER NOT NULL, "kind" TEXT NOT NULL, "date" INTEGER NOT NULL,
  "odometer" INTEGER NULL, "amount" REAL NULL, "price_per_litre" REAL NULL,
  "gauge_bars" INTEGER NULL,
  "is_full" INTEGER NOT NULL DEFAULT 0 CHECK ("is_full" IN (0, 1)),
  "is_anchor" INTEGER NOT NULL DEFAULT 0 CHECK ("is_anchor" IN (0, 1)),
  "note" TEXT NOT NULL DEFAULT '', "fuel_grade" TEXT NULL);
CREATE TABLE "chain_decisions" ("start_entry_id" INTEGER NOT NULL,
  "end_entry_id" INTEGER NOT NULL, "kind" TEXT NOT NULL,
  PRIMARY KEY ("start_entry_id", "end_entry_id"));
CREATE TABLE "app_settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL,
  PRIMARY KEY ("key"));
INSERT INTO "bike_profiles" VALUES (1, 'Hero Glamour', 10.0, 5, 40.0, 65.0,
  0.5, 0.15, 5);
INSERT INTO "log_entries" ("position", "kind", "date", "odometer", "amount",
  "price_per_litre", "gauge_bars", "is_full", "is_anchor", "note",
  "fuel_grade")
  VALUES (0, 'refuel', 1761969600, 83050, 116.0, 116.0, 1, 0, 1, 'kept',
  'premium');
INSERT INTO "app_settings" VALUES ('checkpointLevel', 'bars:1');
PRAGMA user_version = 2;
''';

void main() {
  final catalog = loadCatalog();

  CareRecord oil({String id = 'new', int? odo = 83300}) => CareRecord(
    id: id,
    item: CareItem.engineOil,
    date: DateTime(2026, 11, 10),
    odometer: odo,
    note: 'Castrol 10W-30',
  );

  test('a schema-2 database upgrades to 5, keeps everything, and stores '
      'care records and pump litres', () async {
    final db = AppDatabase(
      NativeDatabase.memory(setup: (raw) => raw.execute(_schema2)),
    );
    addTearDown(db.close);
    final repo = MileageRepository(db);

    final before = await repo.load();
    expect(before.bike!.model, 'Hero Glamour');
    final refuel = before.log.single as RefuelEntry;
    expect((refuel.note, refuel.grade), ('kept', FuelGrade.premium));
    // Schema 4: the old 1-bar checkpoint reads as "just dropped".
    expect(refuel.justDropped, isTrue);
    expect(refuel.ranOut, isFalse);
    expect(refuel.isAnchor, isTrue);
    // Schema 5: no pump litres on old refuels.
    expect(refuel.pumpLitres, isNull);
    expect(before.settings['checkpointLevel'], 'bars:1');
    expect(before.care, isEmpty);

    final id = await repo.saveCare(oil());
    var care = (await repo.load()).care.single;
    expect(
      (care.id, care.item, care.odometer, care.note),
      ('$id', CareItem.engineOil, 83300, 'Castrol 10W-30'),
    );

    await repo.saveCare(oil(id: '$id', odo: 83310));
    care = (await repo.load()).care.single;
    expect(care.odometer, 83310);

    await repo.deleteCare('$id');
    expect((await repo.load()).care, isEmpty);

    await repo.insertEntry(
      RefuelEntry(
        id: 'new',
        date: DateTime(2026, 12, 9),
        amount: 200,
        pricePerLitre: 106,
        pumpLitres: 1.88,
      ),
    );
    final pumped = (await repo.load()).log.last as RefuelEntry;
    expect(pumped.pumpLitres, 1.88);
    expect(pumped.litres, 1.88);

    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, 5);
  });

  group('backup', () {
    test('care records round-trip; version 1 files still load', () {
      final text = encodeBackup(
        Backup(
          bike: null,
          log: const [],
          decisions: const [],
          settings: const {},
          care: [oil(id: '4')],
        ),
        exportedAt: DateTime(2026, 12, 1),
      );
      expect(jsonDecode(text)['version'], 4);
      final back = decodeBackup(text).care.single;
      expect(
        (back.id, back.item, back.odometer),
        ('4', CareItem.engineOil, 83300),
      );

      final v1 = decodeBackup(
        jsonEncode({
          'format': 'merabike-backup',
          'version': 1,
          'exportedAt': '2026-11-01T00:00:00.000',
          'bike': null,
          'entries': <Object>[],
          'decisions': <Object>[],
          'settings': <String, String>{},
        }),
      );
      expect(v1.care, isEmpty);
    });

    test('a care item from a newer version is skipped, not an error', () {
      final text = encodeBackup(
        Backup(
          bike: null,
          log: const [],
          decisions: const [],
          settings: const {},
          care: [oil(id: '4')],
        ),
        exportedAt: DateTime(2026, 12, 1),
      ).replaceFirst('"engineOil"', '"coolant"');
      expect(decodeBackup(text).care, isEmpty);
    });
  });

  group('app state', () {
    late AppDatabase db;
    late MileageRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = MileageRepository(db);
    });
    tearDown(() => db.close());

    Future<AppState> app({FakeCloud? cloud, DateTime? today}) async {
      await loadOwnerData(repo, catalog);
      final state = AppState(
        repo,
        catalog,
        cloud: cloud ?? const NoCloud(),
        clock: () => today ?? DateTime(2026, 11, 24, 10, 30),
      );
      await state.load();
      return state;
    }

    test('care: log it, see the countdown, change the interval', () async {
      final state = await app();
      expect(
        state.careStatusList
            .firstWhere((s) => s.item == CareItem.engineOil)
            .needsFirstRecord,
        isTrue,
      );
      await state.saveCare(oil());
      final status = state.careStatusList.firstWhere(
        (s) => s.item == CareItem.engineOil,
      );
      // The latest reading is the refuel at 83,336 on 14 Nov (after the oil
      // on 10 Nov at 83,300).
      expect(state.currentOdometer, 83336);
      // A Hero Glamour starts from Hero's schedule: oil every 6,000 km.
      expect(state.bikeModel!.model, 'Hero Glamour');
      expect(status.kmLeft, 6000 - 36);

      await state.saveCareInterval(
        CareItem.engineOil,
        const CareInterval(everyKm: 2000),
      );
      expect(
        state.careIntervals[CareItem.engineOil],
        const CareInterval(everyKm: 2000),
      );
      await state.saveCareInterval(CareItem.battery, const CareInterval());
      expect(
        state.careStatusList.map((s) => s.item),
        isNot(contains(CareItem.battery)),
      );
      // Untouched items keep the maker's schedule, and items it leaves out
      // (tyres, for Hero) the typical one.
      expect(
        state.careIntervals[CareItem.chainLube],
        const CareInterval(everyKm: 2000),
      );
      expect(
        state.careIntervals[CareItem.tyres],
        defaultCareIntervals[CareItem.tyres],
      );
      // Only the changes are stored.
      expect(
        jsonDecode((await repo.load()).settings[SettingKeys.careIntervals]!),
        {
          'engineOil': {'km': 2000},
          'battery': <String, Object?>{},
        },
      );
    });

    test('milestones earned before this version are not celebrated; new '
        'ones are, once', () async {
      final state = await app();
      expect(state.milestoneList.where((m) => m.achieved), isNotEmpty);
      expect(state.newMilestones, isEmpty);

      await state.saveCare(oil());
      expect(state.newMilestones.map((m) => m.kind), [MilestoneKind.firstCare]);
      await state.markMilestonesSeen();
      expect(state.newMilestones, isEmpty);
    });

    test('the bike\'s details, theme and last month\'s report', () async {
      final state = await app(today: DateTime(2026, 12, 3));
      await state.saveBikeDetails(
        nickname: 'Kaali',
        registration: 'ts09 ab 1234',
        ownedSince: DateTime(2021, 3, 15),
      );
      expect(state.bikeName, 'Kaali');
      expect(state.bikeRegistration, 'TS09 AB 1234');
      expect(state.bikeOwnedSince, DateTime(2021, 3, 15));

      await state.setThemeMode(ThemeMode.dark);
      expect(state.themeMode, ThemeMode.dark);

      final report = state.pendingReport!;
      expect((report.year, report.month, report.fills), (2026, 11, 5));
      await state.dismissReport(report);
      expect(state.pendingReport, isNull);
    });

    test('an account copy saved by the previous version is the same data: '
        'no question at sign-in', () async {
      // Phase 4 wrote version 1, without "care".
      final copy = await ownerCloudCopy();
      final old = jsonDecode(copy.backupJson) as Map<String, Object?>
        ..['version'] = 1
        ..remove('care');
      final cloud = FakeCloud(
        copy: CloudCopy(
          backupJson: jsonEncode(old),
          refuels: copy.refuels,
          savedAt: copy.savedAt,
        ),
      );
      final state = await app(cloud: cloud);
      await cloud.sendCode('+919876543210');
      await cloud.confirmCode('verification-1', FakeCloud.validCode);

      expect(await state.completeSignIn(), SignInOutcome.upToDate);
      expect(state.syncConflict, isNull);
    });
  });
}
