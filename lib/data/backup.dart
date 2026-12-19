/// The JSON backup format: everything needed to rebuild the app's data after
/// a reinstall. Pure Dart, so it can be tested without a device.
library;

import 'dart:convert';

import '../engine/engine.dart';

const backupFormat = 'merabike-backup';

/// 1: Phase 2. 2: care records ("care"). 3: "ran out" and "just dropped"
/// on refuels (Dec 2026). 4: "pumpLitres" on refuels. Older files still
/// load; an app that reads only an older version refuses a newer file
/// rather than silently dropping data.
const backupVersion = 4;

/// The whole data set. Entry ids are the database ids, as strings.
class Backup {
  const Backup({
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

/// The backup as JSON: indented for files people may open, [compact] for the
/// cloud copy (a Firestore document holds at most 1 MB: years of refuels).
String encodeBackup(
  Backup backup, {
  required DateTime exportedAt,
  bool compact = false,
}) => (compact ? const JsonEncoder() : const JsonEncoder.withIndent('  '))
    .convert({
      'format': backupFormat,
      'version': backupVersion,
      'exportedAt': exportedAt.toIso8601String(),
      'bike': backup.bike == null ? null : bikeToJson(backup.bike!),
      'entries': [for (final entry in backup.log) _entryToJson(entry)],
      'decisions': [
        for (final d in backup.decisions)
          {
            'startEntryId': int.parse(d.startEntryId),
            'endEntryId': int.parse(d.endEntryId),
            'kind': d.kind.name,
          },
      ],
      'settings': backup.settings,
      'care': [
        for (final r in backup.care)
          {
            'id': int.parse(r.id),
            'item': r.item.name,
            'date': r.date.toIso8601String(),
            'odometer': r.odometer,
            'note': r.note,
          },
      ],
    });

/// Parses and fully validates a backup. Throws [FormatException] with a
/// readable message; nothing is half-read.
Backup decodeBackup(String text) {
  final Object? root;
  try {
    root = jsonDecode(text);
  } on FormatException {
    throw const FormatException('This file is not valid JSON.');
  }
  if (root is! Map<String, Object?> || root['format'] != backupFormat) {
    throw const FormatException('This is not a MeraBiKE backup file.');
  }
  final version = root['version'];
  if (version is! int || version > backupVersion) {
    throw FormatException(
      'This backup is version $version; this app reads up to $backupVersion.',
    );
  }
  try {
    final bikeJson = root['bike'];
    final entries = _list(root, 'entries');
    final log = [for (final e in entries) _entryFromJson(_map(e))];
    final ids = {for (final e in log) e.id};
    if (ids.length != log.length) {
      throw const FormatException('two entries share the same id');
    }
    return Backup(
      bike: bikeJson == null ? null : bikeFromJson(_map(bikeJson)),
      log: log,
      decisions: [
        for (final d in _list(root, 'decisions'))
          ChainDecision(
            startEntryId: '${_get<int>(_map(d), 'startEntryId')}',
            endEntryId: '${_get<int>(_map(d), 'endEntryId')}',
            kind: ChainDecisionKind.values.byName(
              _get<String>(_map(d), 'kind'),
            ),
          ),
      ],
      settings: {
        for (final MapEntry(:key, :value) in _map(root['settings']).entries)
          key: '$value',
      },
      care: [
        if (root['care'] != null)
          for (final c in _list(root, 'care')) ?_careFromJson(_map(c)),
      ],
    );
  } on FormatException catch (e) {
    throw FormatException('Backup is damaged: ${e.message}');
  } on ArgumentError catch (e) {
    throw FormatException('Backup has an invalid value: ${e.message}');
  }
}

Map<String, Object?> bikeToJson(Bike bike) => {
  'model': bike.model,
  'tankLitres': bike.tankLitres,
  'gaugeBars': bike.gaugeBars,
  'expectedKmplMin': bike.expectedKmplMin,
  'expectedKmplMax': bike.expectedKmplMax,
  'prefillUncertaintyLitres': bike.prefillUncertaintyLitres,
  'fullUncertaintyLitres': bike.fullUncertaintyLitres,
  'odometerDigits': bike.odometerDigits,
};

Bike bikeFromJson(Map<String, Object?> json) => Bike(
  model: _get<String>(json, 'model'),
  tankLitres: _get<num>(json, 'tankLitres').toDouble(),
  gaugeBars: _get<int>(json, 'gaugeBars'),
  expectedKmplMin: _get<num>(json, 'expectedKmplMin').toDouble(),
  expectedKmplMax: _get<num>(json, 'expectedKmplMax').toDouble(),
  prefillUncertaintyLitres: _get<num>(
    json,
    'prefillUncertaintyLitres',
  ).toDouble(),
  fullUncertaintyLitres: _get<num>(json, 'fullUncertaintyLitres').toDouble(),
  odometerDigits: _get<int>(json, 'odometerDigits'),
);

Map<String, Object?> _entryToJson(LogEntry entry) => switch (entry) {
  RefuelEntry() => {
    'id': int.parse(entry.id),
    'kind': 'refuel',
    'date': entry.date.toIso8601String(),
    'odometer': entry.odometer,
    'amount': entry.amount,
    'pricePerLitre': entry.pricePerLitre,
    'gaugeBars': entry.gaugeBars,
    'isFull': entry.isFull,
    'isAnchor': entry.isAnchor,
    'ranOut': entry.ranOut,
    'justDropped': entry.justDropped,
    'pumpLitres': ?entry.pumpLitres,
    'grade': entry.grade?.name,
    'note': entry.note,
  },
  ServiceEvent() => {
    'id': int.parse(entry.id),
    'kind': 'service',
    'date': entry.date.toIso8601String(),
    'odometer': entry.odometer,
    'note': entry.note,
  },
};

LogEntry _entryFromJson(Map<String, Object?> json) {
  final id = '${_get<int>(json, 'id')}';
  final date = DateTime.tryParse(_get<String>(json, 'date'));
  if (date == null) throw FormatException('entry $id has a bad date');
  return switch (_get<String>(json, 'kind')) {
    'refuel' => RefuelEntry(
      id: id,
      date: date,
      odometer: _opt<int>(json, 'odometer'),
      amount: _get<num>(json, 'amount').toDouble(),
      pricePerLitre: _get<num>(json, 'pricePerLitre').toDouble(),
      gaugeBars: _opt<int>(json, 'gaugeBars'),
      isFull: _get<bool>(json, 'isFull'),
      ranOut: _opt<bool>(json, 'ranOut') ?? false,
      // Before version 3 a checkpoint (isAnchor) with bars was read at the
      // rider's usual moment.
      justDropped:
          _opt<bool>(json, 'justDropped') ??
          (_get<bool>(json, 'isAnchor') &&
              _opt<int>(json, 'gaugeBars') != null),
      pumpLitres: _opt<num>(json, 'pumpLitres')?.toDouble(),
      grade: _gradeFromJson(_opt<String>(json, 'grade')),
      note: _opt<String>(json, 'note') ?? '',
    ),
    'service' => ServiceEvent(
      id: id,
      date: date,
      odometer: _get<int>(json, 'odometer'),
      note: _opt<String>(json, 'note') ?? '',
    ),
    final kind => throw FormatException('entry $id has unknown kind "$kind"'),
  };
}

/// Since version 2. An item this app doesn't know is skipped.
CareRecord? _careFromJson(Map<String, Object?> json) {
  final item = CareItem.values.asNameMap()[_get<String>(json, 'item')];
  final date = DateTime.tryParse(_get<String>(json, 'date'));
  final id = _get<int>(json, 'id');
  if (date == null) throw FormatException('care record $id has a bad date');
  if (item == null) return null;
  return CareRecord(
    id: '$id',
    item: item,
    date: date,
    odometer: _opt<int>(json, 'odometer'),
    note: _opt<String>(json, 'note') ?? '',
  );
}

/// Optional since Phase 3; an unknown name reads as "not recorded".
FuelGrade? _gradeFromJson(String? name) {
  for (final grade in FuelGrade.values) {
    if (grade.name == name) return grade;
  }
  return null;
}

T _get<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! T) throw FormatException('"$key" must be a $T');
  return value;
}

T? _opt<T>(Map<String, Object?> json, String key) =>
    json[key] == null ? null : _get<T>(json, key);

Map<String, Object?> _map(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('expected an object');
  }
  return value;
}

List<Object?> _list(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! List<Object?>) throw FormatException('"$key" must be a list');
  return value;
}
