import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/app/app_state.dart';
import 'package:mera_bike/data/backup.dart';
import 'package:mera_bike/data/database.dart';
import 'package:mera_bike/data/repository.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/fixtures.dart';

/// The Phase 2 (schema 1) tables, as an installed app would have them.
const _schema1 = '''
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
  "note" TEXT NOT NULL DEFAULT '');
CREATE TABLE "chain_decisions" ("start_entry_id" INTEGER NOT NULL,
  "end_entry_id" INTEGER NOT NULL, "kind" TEXT NOT NULL,
  PRIMARY KEY ("start_entry_id", "end_entry_id"));
CREATE TABLE "app_settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL,
  PRIMARY KEY ("key"));
INSERT INTO "log_entries" ("position", "kind", "date", "odometer", "amount",
  "price_per_litre", "gauge_bars", "is_full", "is_anchor", "note")
  VALUES (0, 'refuel', 1761969600, 83050, 116.0, 116.0, 1, 0, 1, 'kept');
PRAGMA user_version = 1;
''';

void main() {
  final catalog = parseBikeCatalog(
    File('assets/bikes.json').readAsStringSync(),
  );

  RefuelEntry refuel({FuelGrade? grade, DateTime? on}) => RefuelEntry(
    id: 'new',
    date: on ?? DateTime(2026, 11, 24),
    amount: 100,
    pricePerLitre: 116,
    grade: grade,
  );

  group('database', () {
    test('a schema-1 database upgrades in place and keeps its data', () async {
      final db = AppDatabase(
        NativeDatabase.memory(setup: (raw) => raw.execute(_schema1)),
      );
      addTearDown(db.close);
      final repo = MileageRepository(db);

      final before = (await repo.load()).log.single as RefuelEntry;
      expect(before.note, 'kept');
      expect(before.odometer, 83050);
      expect(before.grade, isNull);

      await repo.insertEntry(refuel(grade: FuelGrade.premium));
      final after = (await repo.load()).log.last as RefuelEntry;
      expect(after.grade, FuelGrade.premium);

      // Upgraded all the way: 1 → 2 (fuel grade) → 3 (care records).
      final version = await db.customSelect('PRAGMA user_version').getSingle();
      expect(version.data.values.single, 3);
    });
  });

  group('backup file', () {
    test('keeps the fuel grade, and older files without it still load', () {
      final text = encodeBackup(
        Backup(
          bike: null,
          log: [
            RefuelEntry(
              id: '1',
              date: DateTime(2026, 11, 1),
              amount: 116,
              pricePerLitre: 116,
              grade: FuelGrade.lowEthanol,
            ),
          ],
          decisions: const [],
          settings: const {},
        ),
        exportedAt: DateTime(2026, 11, 24),
      );
      final back = decodeBackup(text).log.single as RefuelEntry;
      expect(back.grade, FuelGrade.lowEthanol);

      final old = decodeBackup(text.replaceFirst('"grade": "lowEthanol",', ''));
      expect((old.log.single as RefuelEntry).grade, isNull);
    });
  });

  group('app state', () {
    late AppDatabase db;
    late AppState state;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final repo = MileageRepository(db);
      await loadOwnerData(repo, catalog);
      state = AppState(
        repo,
        catalog,
        clock: () => DateTime(2026, 11, 24, 10, 30),
      );
      await state.load();
    });
    tearDown(() => db.close());

    test('reminders are saved, shown, and cleared', () async {
      await state.saveReminders(
        ReminderSettings(
          serviceEveryKm: 3000,
          insuranceExpiry: DateTime(2026, 12, 4),
        ),
      );
      expect(state.reminderSettings.serviceEveryKm, 3000);
      expect(state.reminderSettings.insuranceExpiry, DateTime(2026, 12, 4));
      final reminders = state.reminders;
      expect(reminders.map((r) => r.kind), [
        ReminderKind.service,
        ReminderKind.insurance,
      ]);
      expect(reminders.first.needsLastService, isTrue);
      expect(reminders.last.state, DueState.dueSoon);

      await state.saveReminders(const ReminderSettings());
      expect(state.reminders, isEmpty);
    });

    test('the last fuel grade used is the next default', () async {
      expect(state.lastFuelGrade, FuelGrade.regular);
      await state.addRefuel(refuel(grade: FuelGrade.lowEthanol));
      expect(state.lastFuelGrade, FuelGrade.lowEthanol);
      await state.addRefuel(refuel());
      expect(state.lastFuelGrade, FuelGrade.lowEthanol, reason: '"Not sure"');
    });
  });
}
