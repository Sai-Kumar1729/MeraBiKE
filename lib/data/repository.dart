import 'package:drift/drift.dart';

import '../engine/engine.dart';
import 'backup.dart';
import 'database.dart';

/// Setting keys.
abstract final class SettingKeys {
  static const lastPricePerLitre = 'lastPricePerLitre';
  static const lastFuelGrade = 'lastFuelGrade';

  /// The rider's checkpoint level, as an `AnchorLevel.key` ("bars:1").
  static const checkpointLevel = 'checkpointLevel';

  /// The rider closed the "sign in to keep your data safe" card.
  static const signInNudgeDismissed = 'signInNudgeDismissed';

  // Reminders. Dates are stored as yyyy-mm-dd.
  static const serviceEveryKm = 'serviceEveryKm';
  static const serviceEveryDays = 'serviceEveryDays';
  static const insuranceExpiry = 'insuranceExpiry';
  static const pucExpiry = 'pucExpiry';

  /// Care intervals the rider changed, as JSON:
  /// {"engineOil": {"km": 3000, "days": 180}, "battery": {}}.
  static const careIntervals = 'careIntervals';

  // The bike's own details (Garage). Dates are stored as yyyy-mm-dd.
  static const bikeNickname = 'bikeNickname';
  static const bikeRegistration = 'bikeRegistration';
  static const bikeOwnedSince = 'bikeOwnedSince';

  /// An unlisted bike's engine size, 'below150' or 'from150'
  /// (`EngineSize.name`, v4.1.5); unset counts as below 150 cc. Listed bikes
  /// take theirs from the catalog. (The 'bikePaint' colour of v4.1.3 is no
  /// longer read: the pictures are photos now.)
  static const bikeEngine = 'bikeEngine';

  /// 'system', 'light' or 'dark'.
  static const themeMode = 'themeMode';

  /// Milestones already celebrated, comma-separated `MilestoneKind` names.
  static const milestonesSeen = 'milestonesSeen';

  /// The last monthly report the rider closed on Home, as yyyy-mm.
  static const reportSeen = 'reportSeen';

  /// 'off' when the rider turned phone notifications off; unset is on.
  static const phoneReminders = 'phoneReminders';

  /// 'yes' once Android's notification permission has been asked for on
  /// its own (after setting a reminder), so it's asked only once.
  static const notificationsAsked = 'notificationsAsked';

  /// 'yes' once the app tour has been finished or skipped.
  static const tourSeen = 'tourSeen';

  // Sharing: off until the rider says yes (Settings → Sharing and privacy).

  /// 'yes' or 'no': share mileage results (with [riderName]) for rankings.
  static const shareResults = 'shareResults';

  /// 'yes' or 'no': send app usage stats.
  static const shareUsage = 'shareUsage';

  /// The name the rider chose to be announced by on leaderboards.
  static const riderName = 'riderName';

  /// 'yes' once the rider answered the offer on Home (either way).
  static const sharingAsked = 'sharingAsked';

  /// 'yes' or 'no' (v4.1.4): collect the rider's logs to improve the app,
  /// asked once at setup. Unset until answered.
  static const shareLogs = 'shareLogs';

  /// The rider's city (v4.1.4), for a starting petrol price.
  static const city = 'city';

  /// 'yes' once the on-screen pointers were shown or skipped (v4.1.4).
  static const pointersSeen = 'pointersSeen';
}

/// Everything stored, as engine types. Entry ids are database ids as strings.
class StoredData {
  const StoredData({
    required this.bike,
    required this.log,
    required this.decisions,
    required this.settings,
    this.care = const [],
  });

  final Bike? bike;
  final List<LogEntry> log;
  final List<ChainDecision> decisions;
  final Map<String, String> settings;
  final List<CareRecord> care;
}

/// Reads and writes the database in engine terms.
class MileageRepository {
  MileageRepository(this.db);

  final AppDatabase db;

  Future<StoredData> load() async {
    final bikeRow = await (db.select(
      db.bikeProfiles,
    )..where((b) => b.id.equals(1))).getSingleOrNull();
    final rows = await (db.select(
      db.logEntries,
    )..orderBy([(e) => OrderingTerm.asc(e.position)])).get();
    final decisions = await db.select(db.chainDecisions).get();
    final settings = await db.select(db.appSettings).get();
    final care = await (db.select(
      db.careRecords,
    )..orderBy([(r) => OrderingTerm.asc(r.date)])).get();
    return StoredData(
      bike: bikeRow == null ? null : _bikeFromRow(bikeRow),
      log: [for (final row in rows) _entryFromRow(row)],
      decisions: [
        for (final d in decisions)
          ChainDecision(
            startEntryId: '${d.startEntryId}',
            endEntryId: '${d.endEntryId}',
            kind: ChainDecisionKind.values.byName(d.kind),
          ),
      ],
      settings: {for (final s in settings) s.key: s.value},
      care: [
        for (final row in care)
          if (_careItem(row.item) case final item?)
            CareRecord(
              id: '${row.id}',
              item: item,
              date: row.date,
              odometer: row.odometer,
              note: row.note,
            ),
      ],
    );
  }

  /// Saves a care record: a new one when its id is 'new'. Returns its id.
  Future<int> saveCare(CareRecord record) async {
    final row = CareRecordsCompanion(
      item: Value(record.item.name),
      date: Value(record.date),
      odometer: Value(record.odometer),
      note: Value(record.note),
    );
    if (record.id == 'new') return db.into(db.careRecords).insert(row);
    final id = int.parse(record.id);
    await (db.update(db.careRecords)..where((r) => r.id.equals(id))).write(row);
    return id;
  }

  Future<void> deleteCare(String id) => (db.delete(
    db.careRecords,
  )..where((r) => r.id.equals(int.parse(id)))).go();

  Future<void> saveBike(Bike bike) =>
      db.into(db.bikeProfiles).insertOnConflictUpdate(_bikeCompanion(bike));

  /// Inserts [entry] at [index] in the log (the end if null) and returns its
  /// new id. The id on [entry] is ignored.
  Future<int> insertEntry(LogEntry entry, {int? index}) =>
      db.transaction(() async {
        final count = await _count();
        final at = (index ?? count).clamp(0, count);
        await db.customUpdate(
          'UPDATE log_entries SET position = position + 1 WHERE position >= ?',
          variables: [Variable.withInt(at)],
          updates: {db.logEntries},
        );
        return db
            .into(db.logEntries)
            .insert(_entryCompanion(entry).copyWith(position: Value(at)));
      });

  /// Saves new values for an existing entry; its place in the log stays.
  Future<void> updateEntry(LogEntry entry) =>
      (db.update(db.logEntries)..where((e) => e.id.equals(int.parse(entry.id))))
          .write(_entryCompanion(entry));

  /// Deletes an entry, closes the gap, and drops decisions that named it.
  Future<void> deleteEntry(String id) => db.transaction(() async {
    final key = int.parse(id);
    final row = await (db.select(
      db.logEntries,
    )..where((e) => e.id.equals(key))).getSingleOrNull();
    if (row == null) return;
    await (db.delete(db.logEntries)..where((e) => e.id.equals(key))).go();
    await db.customUpdate(
      'UPDATE log_entries SET position = position - 1 WHERE position > ?',
      variables: [Variable.withInt(row.position)],
      updates: {db.logEntries},
    );
    await (db.delete(db.chainDecisions)
          ..where((d) => d.startEntryId.equals(key) | d.endEntryId.equals(key)))
        .go();
  });

  Future<void> saveDecision(ChainDecision decision) => db
      .into(db.chainDecisions)
      .insertOnConflictUpdate(
        ChainDecisionsCompanion.insert(
          startEntryId: int.parse(decision.startEntryId),
          endEntryId: int.parse(decision.endEntryId),
          kind: decision.kind.name,
        ),
      );

  Future<void> clearDecision(String startEntryId, String endEntryId) =>
      (db.delete(db.chainDecisions)..where(
            (d) =>
                d.startEntryId.equals(int.parse(startEntryId)) &
                d.endEntryId.equals(int.parse(endEntryId)),
          ))
          .go();

  Future<void> setSetting(String key, String value) => db
      .into(db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );

  Future<void> removeSetting(String key) =>
      (db.delete(db.appSettings)..where((s) => s.key.equals(key))).go();

  /// Replaces everything with [backup], keeping its entry ids so decisions
  /// still point at the right anchors. All or nothing.
  Future<void> replaceAll(Backup backup) => db.transaction(() async {
    await db.delete(db.chainDecisions).go();
    await db.delete(db.logEntries).go();
    await db.delete(db.bikeProfiles).go();
    await db.delete(db.appSettings).go();
    await db.delete(db.careRecords).go();
    final bike = backup.bike;
    if (bike != null) await saveBike(bike);
    for (final (i, entry) in backup.log.indexed) {
      await db
          .into(db.logEntries)
          .insert(
            _entryCompanion(entry)
                .copyWith(id: Value(int.parse(entry.id)), position: Value(i)),
          );
    }
    for (final decision in backup.decisions) {
      await saveDecision(decision);
    }
    for (final MapEntry(:key, :value) in backup.settings.entries) {
      await setSetting(key, value);
    }
    for (final record in backup.care) {
      await db
          .into(db.careRecords)
          .insert(
            CareRecordsCompanion.insert(
              id: Value(int.parse(record.id)),
              item: record.item.name,
              date: record.date,
              odometer: Value(record.odometer),
              note: Value(record.note),
            ),
          );
    }
  });

  Future<int> _count() async {
    final count = db.logEntries.id.count();
    final row = await (db.selectOnly(
      db.logEntries,
    )..addColumns([count])).getSingle();
    return row.read(count)!;
  }
}

Bike _bikeFromRow(BikeRow row) => Bike(
  model: row.model,
  tankLitres: row.tankLitres,
  gaugeBars: row.gaugeBars,
  expectedKmplMin: row.expectedKmplMin,
  expectedKmplMax: row.expectedKmplMax,
  prefillUncertaintyLitres: row.prefillUncertaintyLitres,
  fullUncertaintyLitres: row.fullUncertaintyLitres,
  odometerDigits: row.odometerDigits,
);

BikeProfilesCompanion _bikeCompanion(Bike bike) => BikeProfilesCompanion(
  id: const Value(1),
  model: Value(bike.model),
  tankLitres: Value(bike.tankLitres),
  gaugeBars: Value(bike.gaugeBars),
  expectedKmplMin: Value(bike.expectedKmplMin),
  expectedKmplMax: Value(bike.expectedKmplMax),
  prefillUncertaintyLitres: Value(bike.prefillUncertaintyLitres),
  fullUncertaintyLitres: Value(bike.fullUncertaintyLitres),
  odometerDigits: Value(bike.odometerDigits),
);

LogEntry _entryFromRow(LogRow row) => switch (row.kind) {
  'service' => ServiceEvent(
    id: '${row.id}',
    date: row.date,
    odometer: row.odometer!,
    note: row.note,
  ),
  _ => RefuelEntry(
    id: '${row.id}',
    date: row.date,
    odometer: row.odometer,
    amount: row.amount!,
    pricePerLitre: row.pricePerLitre!,
    gaugeBars: row.gaugeBars,
    isFull: row.isFull,
    ranOut: row.ranOut,
    justDropped: row.justDropped && row.gaugeBars != null,
    pumpLitres: row.pumpLitres,
    grade: _grade(row.fuelGrade),
    note: row.note,
  ),
};

/// Unknown items (from a newer app version) are skipped.
CareItem? _careItem(String name) => CareItem.values.asNameMap()[name];

/// Unknown names (say, from a newer app version) read as "not recorded".
FuelGrade? _grade(String? name) {
  for (final grade in FuelGrade.values) {
    if (grade.name == name) return grade;
  }
  return null;
}

/// Every column except id and position.
LogEntriesCompanion _entryCompanion(LogEntry entry) => switch (entry) {
  RefuelEntry() => LogEntriesCompanion(
    kind: const Value('refuel'),
    date: Value(entry.date),
    odometer: Value(entry.odometer),
    amount: Value(entry.amount),
    pricePerLitre: Value(entry.pricePerLitre),
    gaugeBars: Value(entry.gaugeBars),
    isFull: Value(entry.isFull),
    isAnchor: Value(entry.isAnchor),
    ranOut: Value(entry.ranOut),
    justDropped: Value(entry.justDropped),
    pumpLitres: Value(entry.pumpLitres),
    fuelGrade: Value(entry.grade?.name),
    note: Value(entry.note),
  ),
  ServiceEvent() => LogEntriesCompanion(
    kind: const Value('service'),
    date: Value(entry.date),
    odometer: Value(entry.odometer),
    amount: const Value(null),
    pricePerLitre: const Value(null),
    gaugeBars: const Value(null),
    isFull: const Value(false),
    isAnchor: const Value(false),
    ranOut: const Value(false),
    justDropped: const Value(false),
    pumpLitres: const Value(null),
    fuelGrade: const Value(null),
    note: Value(entry.note),
  ),
};
