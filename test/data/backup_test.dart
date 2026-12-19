import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/data/backup.dart';
import 'package:mera_bike/engine/engine.dart';

void main() {
  final bike = Bike(
    model: 'Hero Glamour',
    tankLitres: 10,
    gaugeBars: 5,
    expectedKmplMin: 40,
    expectedKmplMax: 65,
    prefillUncertaintyLitres: 0.6,
    odometerDigits: 6,
  );
  final log = <LogEntry>[
    RefuelEntry(
      id: '1',
      date: DateTime(2026, 11, 1, 9),
      odometer: 83050,
      amount: 116,
      pricePerLitre: 116,
      gaugeBars: 1,
      justDropped: true,
      note: 'placeholder date',
    ),
    RefuelEntry(
      id: '2',
      date: DateTime(2026, 11, 4),
      amount: 416.5,
      pricePerLitre: 116,
      pumpLitres: 3.59,
    ),
    ServiceEvent(
      id: '7',
      date: DateTime(2026, 11, 5),
      odometer: 83200,
      note: 'oil change',
    ),
    RefuelEntry(
      id: '3',
      date: DateTime(2026, 11, 6),
      odometer: 83250,
      amount: 500,
      pricePerLitre: 116,
      isFull: true,
    ),
    RefuelEntry(
      id: '9',
      date: DateTime(2026, 11, 7),
      odometer: 83400,
      amount: 900,
      pricePerLitre: 116,
      ranOut: true,
    ),
  ];
  const decisions = [
    ChainDecision(
      startEntryId: '1',
      endEntryId: '3',
      kind: ChainDecisionKind.accept,
    ),
  ];

  test('a version-2 checkpoint with bars reads as "just dropped"', () {
    final text = encodeBackup(
      Backup(bike: bike, log: log, decisions: decisions, settings: const {}),
      exportedAt: DateTime(2026, 11, 24),
    );
    final old = jsonDecode(text) as Map<String, Object?>;
    old['version'] = 2;
    for (final e in old['entries']! as List) {
      (e as Map).remove('justDropped');
      e.remove('ranOut');
    }
    final back = decodeBackup(jsonEncode(old));
    expect((back.log[0] as RefuelEntry).justDropped, isTrue);
    expect((back.log[1] as RefuelEntry).justDropped, isFalse);
    expect((back.log[3] as RefuelEntry).justDropped, isFalse, reason: 'full');
  });

  test('export then import gives back the same data', () {
    final text = encodeBackup(
      Backup(
        bike: bike,
        log: log,
        decisions: decisions,
        settings: const {'lastPricePerLitre': '116.0'},
      ),
      exportedAt: DateTime(2026, 11, 24),
    );
    final back = decodeBackup(text);

    expect(back.bike!.odometerDigits, 6);
    expect(back.bike!.prefillUncertaintyLitres, 0.6);
    expect(back.log.map((e) => e.id), ['1', '2', '7', '3', '9']);
    final first = back.log[0] as RefuelEntry;
    expect(first.odometer, 83050);
    expect(first.isAnchor, isTrue);
    expect(first.justDropped, isTrue);
    expect((back.log[4] as RefuelEntry).ranOut, isTrue);
    expect(first.gaugeBars, 1);
    expect(first.note, 'placeholder date');
    expect((back.log[1] as RefuelEntry).amount, 416.5);
    expect((back.log[1] as RefuelEntry).pumpLitres, 3.59);
    expect((back.log[1] as RefuelEntry).litres, 3.59);
    expect(first.pumpLitres, isNull);
    expect((back.log[2] as ServiceEvent).note, 'oil change');
    expect((back.log[3] as RefuelEntry).isFull, isTrue);
    expect(back.log[0].date, DateTime(2026, 11, 1, 9));
    expect(back.decisions.single.kind, ChainDecisionKind.accept);
    expect(back.settings, {'lastPricePerLitre': '116.0'});
  });

  test('a file that is not a backup is refused with a clear message', () {
    expect(
      () => decodeBackup('not json'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          'This file is not valid JSON.',
        ),
      ),
    );
    expect(
      () => decodeBackup('{"hello": 1}'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('not a MeraBiKE backup'),
        ),
      ),
    );
  });

  test('a damaged backup is refused, not half-read', () {
    final text = encodeBackup(
      Backup(bike: bike, log: log, decisions: decisions, settings: const {}),
      exportedAt: DateTime(2026, 11, 24),
    ).replaceFirst('"pricePerLitre": 116.0', '"pricePerLitre": 0');
    expect(
      () => decodeBackup(text),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('invalid value'),
        ),
      ),
    );
  });

  test('version 3 files (before pump litres) still load', () {
    final json = jsonDecode(
      encodeBackup(
        Backup(bike: bike, log: log, decisions: decisions, settings: {}),
        exportedAt: DateTime(2026, 12, 9),
      ),
    ) as Map<String, Object?>;
    json['version'] = 3;
    for (final entry in json['entries']! as List<Object?>) {
      (entry! as Map<String, Object?>).remove('pumpLitres');
    }
    final back = decodeBackup(jsonEncode(json));
    final top = back.log[1] as RefuelEntry;
    expect(top.pumpLitres, isNull);
    expect(top.litres, closeTo(416.5 / 116, 1e-9));
  });

  test('a backup from a newer app version is refused', () {
    expect(
      () => decodeBackup('{"format": "merabike-backup", "version": 99}'),
      throwsFormatException,
    );
  });
}
