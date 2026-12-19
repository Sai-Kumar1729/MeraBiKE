import 'dart:io';

import 'package:mera_bike/data/repository.dart';
import 'package:mera_bike/engine/engine.dart';

/// Test data only: the app itself starts empty.

List<BikeModel> loadCatalog() =>
    parseBikeCatalog(File('assets/bikes.json').readAsStringSync());

/// The owner's first five refuels (Hero Glamour, ₹116/L), on placeholder
/// dates: a 1-bar checkpoint on 1 Nov, ₹416 and ₹400 top-ups, the next 1-bar
/// checkpoint on 12 Nov (258 km on 8.03 L ≈ 32.1 km/L), then ₹160.
List<RefuelEntry> ownerLog() {
  RefuelEntry refuel(
    int day,
    double amount, {
    int? odometer,
    int? bars,
    bool checkpoint = false,
  }) => RefuelEntry(
    id: 'new',
    date: DateTime(2026, 11, day, 9),
    odometer: odometer,
    amount: amount,
    pricePerLitre: 116,
    gaugeBars: bars,
    justDropped: checkpoint,
  );

  return [
    refuel(1, 116, odometer: 83050, bars: 1, checkpoint: true),
    refuel(4, 416),
    refuel(8, 400),
    refuel(12, 116, odometer: 83308, bars: 1, checkpoint: true),
    refuel(14, 160, odometer: 83336),
  ];
}

/// A rider who set up a Hero Glamour (1-bar checkpoints) and logged the
/// owner's five refuels.
Future<void> loadOwnerData(
  MileageRepository repo,
  List<BikeModel> catalog,
) async {
  final glamour = catalog.firstWhere((m) => m.model == 'Hero Glamour');
  await repo.saveBike(glamour.toBike());
  await repo.setSetting(
    SettingKeys.checkpointLevel,
    const AnchorLevel.bars(1).key,
  );
  for (final entry in ownerLog()) {
    await repo.insertEntry(entry);
  }
  await repo.setSetting(SettingKeys.lastPricePerLitre, '116');
}
