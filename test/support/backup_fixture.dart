import 'package:drift/native.dart';
import 'package:mera_bike/data/backup.dart';
import 'package:mera_bike/data/cloud_account.dart';
import 'package:mera_bike/data/database.dart';
import 'package:mera_bike/data/repository.dart';

import 'fixtures.dart';

/// The owner's data as an account's saved copy (or a backup file).
Future<CloudCopy> ownerCloudCopy() async {
  final db = AppDatabase(NativeDatabase.memory());
  try {
    final repo = MileageRepository(db);
    await loadOwnerData(repo, loadCatalog());
    final data = await repo.load();
    return CloudCopy(
      backupJson: encodeBackup(
        Backup(
          bike: data.bike,
          log: data.log,
          decisions: data.decisions,
          settings: data.settings,
        ),
        exportedAt: DateTime(2026, 11, 20),
        compact: true,
      ),
      refuels: data.log.length,
      savedAt: DateTime(2026, 11, 20, 18),
    );
  } finally {
    await db.close();
  }
}
