import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mera_bike/app/app_state.dart';
import 'package:mera_bike/data/backup.dart';
import 'package:mera_bike/data/cloud_account.dart';
import 'package:mera_bike/data/database.dart';
import 'package:mera_bike/data/repository.dart';
import 'package:mera_bike/engine/engine.dart';

import '../support/backup_fixture.dart';
import '../support/fake_cloud.dart';
import '../support/fixtures.dart';

void main() {
  late AppDatabase db;
  late MileageRepository repo;
  final catalog = loadCatalog();

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = MileageRepository(db);
  });
  tearDown(() => db.close());

  Future<AppState> app(FakeCloud cloud, {bool ownerData = true}) async {
    if (ownerData) await loadOwnerData(repo, catalog);
    final state = AppState(
      repo,
      catalog,
      cloud: cloud,
      clock: () => DateTime(2026, 11, 24, 10, 30),
    );
    await state.load();
    return state;
  }

  RefuelEntry topUp() => RefuelEntry(
    id: 'new',
    date: DateTime(2026, 11, 20),
    amount: 100,
    pricePerLitre: 116,
  );

  Future<void> signIn(FakeCloud cloud) async {
    await cloud.sendCode('+919876543210');
    await cloud.confirmCode('verification-1', FakeCloud.validCode);
  }

  test('a new account gets the phone\'s data, then every change', () async {
    final cloud = FakeCloud();
    final state = await app(cloud);
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.uploaded);
    expect(decodeBackup(cloud.copy!.backupJson).log, hasLength(5));
    expect(cloud.copy!.refuels, 5);

    await state.addRefuel(topUp());
    await state.cloudSaved();
    expect(decodeBackup(cloud.copy!.backupJson).log, hasLength(6));
    expect(state.lastCloudSave, DateTime(2026, 11, 24, 10, 30));
  });

  test('an empty phone gets the account\'s data back', () async {
    final cloud = FakeCloud(copy: await ownerCloudCopy());
    final state = await app(cloud, ownerData: false);
    expect(state.onboardingDone, isFalse);
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.restored);
    expect(state.onboardingDone, isTrue);
    expect(state.bike!.model, 'Hero Glamour');
    expect(state.refuelCount, 5);
    expect(state.checkpointLevel, const AnchorLevel.bars(1));
    expect(cloud.uploads, isEmpty);
  });

  test('the same data on both sides: nothing to do', () async {
    final cloud = FakeCloud(copy: await ownerCloudCopy());
    final state = await app(cloud);
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.upToDate);
    expect(state.cloudInSync, isTrue);
    expect(cloud.uploads, isEmpty);
  });

  test('every caller shares one sync, so a restore happens once', () async {
    final cloud = FakeCloud(copy: await ownerCloudCopy());
    final state = await app(cloud, ownerData: false);
    await signIn(cloud);

    final first = state.completeSignIn();
    final second = state.completeSignIn();
    expect(identical(first, second), isTrue);
    expect(await second, SignInOutcome.restored);
  });

  group('phone and account differ', () {
    late FakeCloud cloud;
    late AppState state;

    setUp(() async {
      cloud = FakeCloud(copy: await ownerCloudCopy());
      state = await app(cloud);
      await state.addRefuel(topUp());
      await signIn(cloud);
      expect(await state.completeSignIn(), SignInOutcome.conflict);
    });

    test('nothing is uploaded until the rider chooses', () async {
      expect(state.syncConflict!.phoneRefuels, 6);
      expect(state.syncConflict!.cloud.refuels, 5);
      await state.addRefuel(topUp());
      await state.cloudSaved();
      expect(cloud.uploads, isEmpty);
      expect(cloud.copy!.refuels, 5);
    });

    test('"use my account\'s" replaces the phone\'s data', () async {
      await state.resolveConflict(useAccount: true);
      expect(state.refuelCount, 5);
      expect(state.syncConflict, isNull);
      expect(cloud.uploads, isEmpty);
    });

    test('"keep this phone\'s" replaces the account\'s data', () async {
      await state.resolveConflict(useAccount: false);
      await state.cloudSaved();
      expect(cloud.copy!.refuels, 6);
      expect(state.syncConflict, isNull);
    });
  });

  test('offline at sign-in: nothing is overwritten; trying again later '
      'syncs', () async {
    final cloud = FakeCloud(copy: await ownerCloudCopy());
    final state = await app(cloud);
    cloud.offline = true;
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.failed);
    expect(state.cloudError, contains('No internet'));
    expect(state.cloudInSync, isFalse);

    cloud.offline = false;
    await state.addRefuel(topUp());
    await state.cloudSaved();
    expect(cloud.uploads, isEmpty, reason: 'the account was never read');

    expect(await state.retrySync(), SignInOutcome.conflict);
  });

  test('a sign-in kept from the last launch is checked at start', () async {
    final cloud = FakeCloud(
      copy: await ownerCloudCopy(),
      signedInAs: '+919876543210',
    );
    final state = await app(cloud);
    state.watchAccount();

    expect(await state.completeSignIn(), SignInOutcome.upToDate);
    await state.addRefuel(topUp());
    await state.cloudSaved();
    expect(cloud.copy!.refuels, 6);
    state.dispose();
  });

  test('after signing out, changes stay on the phone', () async {
    final cloud = FakeCloud();
    final state = await app(cloud);
    await signIn(cloud);
    await state.completeSignIn();
    await state.signOut();

    await state.addRefuel(topUp());
    await state.cloudSaved();
    expect(cloud.copy!.refuels, 5, reason: 'the upload from sign-in only');
    expect(state.signedIn, isFalse);
  });

  test('the same data in a different key order is still the same', () async {
    final owner = await ownerCloudCopy();
    final json = jsonDecode(owner.backupJson) as Map<String, Object?>;
    final settings = json['settings']! as Map<String, Object?>;
    json['settings'] = Map.fromEntries(settings.entries.toList().reversed);
    final cloud = FakeCloud(
      copy: CloudCopy(
        backupJson: jsonEncode(Map.fromEntries(json.entries.toList().reversed)),
        refuels: owner.refuels,
        savedAt: owner.savedAt,
      ),
    );
    final state = await app(cloud);
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.upToDate);
  });

  test('a bike just set up is not replaced by an empty account copy', () async {
    final cloud = FakeCloud(
      copy: const CloudCopy(
        backupJson:
            '{"format":"merabike-backup","version":1,'
            '"exportedAt":"2026-11-20T18:00:00.000","bike":null,'
            '"log":[],"decisions":[],"settings":{}}',
        refuels: 0,
        savedAt: null,
      ),
    );
    final state = await app(cloud, ownerData: false);
    await state.saveBike(catalog.first.toBike());
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.uploaded);
    expect(state.bike!.model, catalog.first.model);
    await state.cloudSaved();
    expect(
      decodeBackup(cloud.copy!.backupJson).bike!.model,
      catalog.first.model,
    );
  });

  test('a bike just set up gives way to an account that has refuels', () async {
    final cloud = FakeCloud(copy: await ownerCloudCopy());
    final state = await app(cloud, ownerData: false);
    await state.saveBike(catalog.last.toBike());
    await signIn(cloud);

    expect(await state.completeSignIn(), SignInOutcome.restored);
    expect(state.bike!.model, 'Hero Glamour');
    expect(state.refuelCount, 5);
  });

  test('a sign-in nudge only once there is something to lose', () async {
    final cloud = FakeCloud();
    final state = await app(cloud, ownerData: false);
    await state.saveBike(catalog.first.toBike());
    expect(state.showSignInNudge, isFalse);

    await state.addRefuel(topUp());
    expect(state.showSignInNudge, isTrue);
    await state.dismissSignInNudge();
    expect(state.showSignInNudge, isFalse);
  });
}
