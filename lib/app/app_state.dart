import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import 'version.dart';

import '../data/android_bridge.dart';
import '../data/community.dart';
import '../data/phone_notifier.dart';
import '../data/backup.dart';
import '../data/cloud_account.dart';
import '../data/repository.dart';
import '../engine/engine.dart';

/// What a saved refuel did, so the screen can respond: a quiet "saved", the
/// start of a measurement, or a new result worth celebrating.
sealed class RefuelOutcome {
  const RefuelOutcome();
}

final class RefuelSaved extends RefuelOutcome {
  const RefuelSaved();
}

final class MeasuringStarted extends RefuelOutcome {
  const MeasuringStarted();
}

final class NewResult extends RefuelOutcome {
  const NewResult({required this.chain, required this.previous});

  final Chain chain;

  /// The previous result, for "compared with last time"; null for the
  /// rider's very first result.
  final Chain? previous;

  bool get isFirst => previous == null;
}

enum SignInOutcome { uploaded, restored, upToDate, conflict, failed }

/// The phone and the account both hold different data; the rider chooses.
class SyncConflict {
  const SyncConflict({required this.cloud, required this.phoneRefuels});

  final CloudCopy cloud;
  final int phoneRefuels;
}

/// The app's data and the engine's view of it. Every change is written to
/// the database first, then everything is reloaded and re-analysed, so the
/// screens always show what is stored. When the rider is signed in, every
/// change is also copied to their account.
class AppState extends ChangeNotifier {
  AppState(
    this._repo,
    this.catalog, {
    this.bridge = const AndroidBridge(),
    this.cloud = const NoCloud(),
    this.notifier = const NoNotifier(),
    this.community = const NoCommunity(),
    this.usage = const NoUsageStats(),
    CityPrices? prices,
    DateTime Function()? clock,
  }) : prices = prices ?? CityPrices.none,
       _clock = clock ?? DateTime.now;

  /// Petrol prices by city (assets/fuel_prices.json).
  final CityPrices prices;

  final MileageRepository _repo;

  /// Bike models from assets/bikes.json.
  final List<BikeModel> catalog;

  final AndroidBridge bridge;
  final CloudAccount cloud;
  final PhoneNotifier notifier;

  /// Shared mileage and the bike rankings (only with the rider's yes).
  final CommunityService community;

  /// App usage stats (only with the rider's yes).
  final UsageStats usage;
  final DateTime Function() _clock;

  StoredData _data = const StoredData(
    bike: null,
    log: [],
    decisions: [],
    settings: {},
  );
  LogAnalysis? _analysis;

  /// The rider's bike, with its model's current expected range and maker's
  /// gauge levels from the catalog ([withCatalogModel]).
  Bike? get bike => _bike;
  Bike? _bike;
  List<LogEntry> get log => _data.log;
  DateTime get today => _clock();
  int get refuelCount => log.fills.length;

  /// Null until a bike is set up.
  LogAnalysis? get analysis => _analysis;

  String? _setting(String key) => _data.settings[key];

  /// First run is done once the rider has set up their bike (or restored
  /// an account or a backup that has one).
  bool get onboardingDone => bike != null;

  /// The gauge level the rider refuels at; refuels there are checkpoints.
  AnchorLevel get checkpointLevel =>
      AnchorLevel.parse(_setting(SettingKeys.checkpointLevel)) ??
      const AnchorLevel.bars(1);

  double? get lastPricePerLitre =>
      double.tryParse(_setting(SettingKeys.lastPricePerLitre) ?? '');

  /// The rider's city, if they gave one (v4.1.4).
  String? get city => _nonEmpty(_setting(SettingKeys.city));

  /// Today's listed price in the rider's city, if it's on the list.
  CityPrice? get cityPrice => prices.of(city);

  /// The price a new refuel starts with: the rider's last, else their
  /// city's (owner, v4.1.4: "a default petrol rate as per user city").
  double? get startingPrice => lastPricePerLitre ?? cityPrice?.petrol;

  /// The rider's own price, typed on Home (it replaces the city's).
  Future<void> savePrice(double pricePerLitre) async {
    await _put(SettingKeys.lastPricePerLitre, '$pricePerLitre');
    await _changed();
  }

  /// Name and city, from setup (v4.1.4) or Settings.
  Future<void> saveProfile({String? name, String? city}) async {
    await _put(SettingKeys.riderName, _nonEmpty(name?.trim()));
    await _put(SettingKeys.city, _nonEmpty(city?.trim()));
    await _changed();
  }

  /// The fuel grade used last, so the next refuel starts with it.
  FuelGrade get lastFuelGrade =>
      FuelGrade.values.asNameMap()[_setting(SettingKeys.lastFuelGrade)] ??
      FuelGrade.regular;

  /// The most recent odometer reading in the log, as shown on the bike.
  int? get lastOdometer {
    for (final entry in log.reversed) {
      final reading = entry.odometer;
      if (reading != null) return reading;
    }
    return null;
  }

  /// The catalog entry for the bike, if its model is listed.
  BikeModel? get bikeModel {
    final model = bike?.model;
    for (final m in catalog) {
      if (m.model == model) return m;
    }
    return null;
  }

  /// The newest result that counts (in range, or kept by the rider); null
  /// before the first one.
  Chain? get latestResult =>
      analysis?.chains.where((c) => c.status == ChainStatus.closed).lastOrNull;

  // Insights.

  CostPerKm? get rupeesPerKm => costPerKm(log, analysis?.current);
  List<MonthSpend> get spendByMonth => monthlySpend(log);
  double get spendLast30Days => spendInLastDays(log, today);
  GradeComparison? get gradeComparison =>
      analysis == null ? null : compareGrades(analysis!);
  TrendSeries? get trend => analysis == null ? null : trendSeries(analysis!);

  // Reminders.

  ReminderSettings get reminderSettings => ReminderSettings(
    serviceEveryKm: int.tryParse(_setting(SettingKeys.serviceEveryKm) ?? ''),
    serviceEveryDays: int.tryParse(
      _setting(SettingKeys.serviceEveryDays) ?? '',
    ),
    insuranceExpiry: DateTime.tryParse(
      _setting(SettingKeys.insuranceExpiry) ?? '',
    ),
    pucExpiry: DateTime.tryParse(_setting(SettingKeys.pucExpiry) ?? ''),
  );

  List<ReminderStatus> get reminders => analysis == null
      ? const []
      : reminderStatuses(
          log: log,
          analysis: analysis!,
          settings: reminderSettings,
          today: today,
        );

  // Care.

  List<CareRecord> get careRecords => _data.care;

  /// Where the care intervals start: the maker's schedule for a listed bike,
  /// typical ones for the rest.
  Map<CareItem, CareInterval> get careStartingIntervals =>
      careDefaults(bikeModel?.care ?? const {});

  /// The rider's intervals, with the starting ones for items they haven't
  /// changed.
  Map<CareItem, CareInterval> get careIntervals {
    final intervals = careStartingIntervals;
    final stored = _setting(SettingKeys.careIntervals);
    if (stored == null) return intervals;
    try {
      final json = jsonDecode(stored) as Map<String, Object?>;
      for (final MapEntry(:key, :value) in json.entries) {
        final item = CareItem.values.asNameMap()[key];
        if (item == null || value is! Map<String, Object?>) continue;
        intervals[item] = CareInterval(
          everyKm: value['km'] as int?,
          everyDays: value['days'] as int?,
        );
      }
    } on Object {
      // A damaged setting falls back to the defaults.
    }
    return intervals;
  }

  /// The bike's latest odometer reading, from refuels, services and care.
  int? get currentOdometer => latestOdometerReading(log, careRecords);

  List<CareStatus> get careStatusList => bike == null
      ? const []
      : careStatuses(
          records: careRecords,
          intervals: careIntervals,
          odometer: currentOdometer,
          bike: bike!,
          today: today,
        );

  Future<void> saveCare(CareRecord record) async {
    await _repo.saveCare(record);
    await _changed();
    track('care_logged', {'item': record.item.name});
  }

  Future<void> deleteCare(String id) async {
    await _repo.deleteCare(id);
    await _changed();
  }

  Future<void> saveCareInterval(CareItem item, CareInterval interval) async {
    final intervals = careIntervals..[item] = interval;
    final start = careStartingIntervals;
    await _repo.setSetting(
      SettingKeys.careIntervals,
      jsonEncode({
        for (final MapEntry(:key, :value) in intervals.entries)
          if (value != start[key])
            key.name: {'km': ?value.everyKm, 'days': ?value.everyDays},
      }),
    );
    await _changed();
  }

  // The bike's own details.

  String? get bikeNickname => _nonEmpty(_setting(SettingKeys.bikeNickname));
  String? get bikeRegistration =>
      _nonEmpty(_setting(SettingKeys.bikeRegistration));
  DateTime? get bikeOwnedSince =>
      DateTime.tryParse(_setting(SettingKeys.bikeOwnedSince) ?? '');

  /// Which of the two pictures shows the bike (v4.1.5): a listed model's
  /// engine size from the catalog; for an unlisted bike, the rider's answer
  /// at setup (below 150 cc unless they said otherwise).
  EngineSize get engineSize =>
      bikeModel?.engineSize ??
      (_setting(SettingKeys.bikeEngine) == EngineSize.from150.name
          ? EngineSize.from150
          : EngineSize.below150);

  /// An unlisted bike's engine size; null for a listed one (the catalog
  /// knows it).
  Future<void> saveEngineSize(EngineSize? size) async {
    await _put(SettingKeys.bikeEngine, size?.name);
    await _changed();
  }

  /// The bike's name for headings: its nickname, else its model.
  String get bikeName => bikeNickname ?? bike?.model ?? 'My bike';

  /// Saves Garage's bike details.
  Future<void> saveBikeDetails({
    String? nickname,
    String? registration,
    DateTime? ownedSince,
  }) async {
    await _put(SettingKeys.bikeNickname, _nonEmpty(nickname?.trim()));
    await _put(
      SettingKeys.bikeRegistration,
      _nonEmpty(registration?.trim().toUpperCase()),
    );
    await _put(SettingKeys.bikeOwnedSince, _isoDay(ownedSince));
    await _changed();
  }

  // Appearance.

  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_setting(SettingKeys.themeMode)] ??
      ThemeMode.system;

  Future<void> setThemeMode(ThemeMode mode) async {
    await _put(
      SettingKeys.themeMode,
      mode == ThemeMode.system ? null : mode.name,
    );
    await _changed();
  }

  // Sharing: mileage for the rankings, and app usage stats. Both are off
  // until the rider says yes, and can be turned off (and what was shared
  // deleted) at any time.

  bool get sharingAvailable => community.isAvailable;
  bool get sharesResults => _setting(SettingKeys.shareResults) == 'yes';
  bool get sharesUsage => _setting(SettingKeys.shareUsage) == 'yes';
  String? get riderName => _nonEmpty(_setting(SettingKeys.riderName));

  /// Offered once on Home, after the rider's first result: there is then
  /// something worth comparing.
  bool get shouldOfferSharing =>
      sharingAvailable &&
      _setting(SettingKeys.sharingAsked) == null &&
      latestResult != null;

  /// Why the last share failed, to show in Sharing and privacy.
  String? get sharingError => _sharingError;
  String? _sharingError;
  String? _lastShared;
  Future<void>? _pendingShare;

  /// The rider's choice, from the Home offer or Settings. Turning mileage
  /// off deletes what was shared; turning usage off forgets this phone's
  /// usage id.
  Future<void> saveSharing({
    required bool results,
    required bool usageStats,
    String? name,
  }) => _saveSharing(
    results: results,
    usageStats: usageStats,
    name: name,
    withdrawIfStopped: true,
  );

  Future<void> _saveSharing({
    required bool results,
    required bool usageStats,
    required String? name,
    required bool withdrawIfStopped,
  }) async {
    final wasSharing = sharesResults && withdrawIfStopped;
    await _put(SettingKeys.shareResults, results ? 'yes' : 'no');
    await _put(SettingKeys.shareUsage, usageStats ? 'yes' : 'no');
    await _put(SettingKeys.riderName, _nonEmpty(name?.trim()));
    await _put(SettingKeys.sharingAsked, 'yes');
    await usage.setEnabled(usageStats);
    if (!usageStats) await usage.reset();
    if (wasSharing && !results) await _withdrawShared();
    _lastShared = null; // a new name or choice: share again
    await _changed();
  }

  /// "Not now" on the Home offer: not asked again (Settings has it).
  Future<void> dismissSharingOffer() async {
    await _put(SettingKeys.sharingAsked, 'yes');
    await load();
  }

  /// "Delete what I've shared": the mileage record goes (even if an earlier
  /// attempt failed offline), and usage stats stop.
  Future<void> deleteSharedData() async {
    await _withdrawShared();
    if (sharesLogs) await saveLogsSharing(false);
    await _saveSharing(
      results: false,
      usageStats: false,
      name: riderName,
      withdrawIfStopped: false,
    );
  }

  Future<void> _withdrawShared() async {
    try {
      await community.withdraw();
      _sharingError = null;
    } on CommunityException catch (e) {
      _sharingError = e.message;
    }
    _lastShared = null;
  }

  /// Completes when the latest share has finished (tests wait on this).
  Future<void> shared() => _pendingShare ?? Future.value();

  /// Sends the rider's record when it changed. Saved locally first, like
  /// the account copy; a failure is kept to show, not thrown.
  Future<void> _shareResults() {
    final bike = this.bike;
    final analysis = this.analysis;
    final name = riderName;
    if (!sharingAvailable || !sharesResults || bike == null) {
      return Future.value();
    }
    if (analysis == null || name == null) return Future.value();
    final record = communityRecord(
      name: name,
      model: bike.model,
      listed: bikeModel != null,
      analysis: analysis,
      log: log,
    );
    if (record == null) return Future.value();
    final json = record.toJson();
    final key = jsonEncode(json);
    if (key == _lastShared) return Future.value();
    _lastShared = key;
    return _pendingShare = community
        .share(json)
        .then((_) => _sharingError = null)
        .catchError((Object e) {
          _sharingError = e is CommunityException ? e.message : '$e';
          _lastShared = null; // try again on the next change
          return null;
        })
        .whenComplete(notifyListeners);
  }

  // Collected logs (v4.1.4): asked once at setup; off until yes. Kept on the
  // phone until a build with the cloud can send them.

  bool get sharesLogs => _setting(SettingKeys.shareLogs) == 'yes';

  /// The rider answered the setup question (either way).
  bool get logsAsked => _setting(SettingKeys.shareLogs) != null;
  String? _lastLogs;
  Future<void>? _pendingLogs;

  /// "Allow" (or Settings): the rider's logs and how they use the app, to
  /// improve it. "Not now" or turning it off deletes what was sent.
  Future<void> saveLogsSharing(bool allow) async {
    final was = sharesLogs;
    await _put(SettingKeys.shareLogs, allow ? 'yes' : 'no');
    await _put(SettingKeys.shareUsage, allow ? 'yes' : 'no');
    await usage.setEnabled(allow);
    if (!allow) await usage.reset();
    if (was && !allow) {
      try {
        await community.withdrawLogs();
      } on CommunityException catch (e) {
        _sharingError = e.message;
      }
    }
    _lastLogs = null;
    await _changed();
  }

  /// Completes when the latest log upload has finished (tests wait on it).
  Future<void> logsShared() => _pendingLogs ?? Future.value();

  /// What is collected: who (the name they gave), where (their city), the
  /// bike, every refuel and reading, and the mileage. Never the phone
  /// number, the number plate or a location.
  Map<String, Object?>? get logsRecord {
    final bike = this.bike;
    if (bike == null) return null;
    final current = analysis?.current;
    const kept = {
      SettingKeys.checkpointLevel,
      SettingKeys.careIntervals,
      SettingKeys.city,
      SettingKeys.bikeEngine,
    };
    return {
      'name': riderName,
      'city': city,
      'model': bike.model,
      'listed': bikeModel != null,
      'appVersion': appVersion,
      'refuels': refuelCount,
      'kmpl': current?.kmpl,
      'low': current?.band.low,
      'high': current?.band.high,
      'log': encodeBackup(
        Backup(
          bike: bike,
          log: log,
          decisions: _data.decisions,
          settings: {
            for (final MapEntry(:key, :value) in _data.settings.entries)
              if (kept.contains(key)) key: value,
          },
          care: careRecords,
        ),
        exportedAt: DateTime(today.year, today.month, today.day),
        compact: true,
      ),
    };
  }

  Future<void> _shareLogs() {
    if (!sharingAvailable || !sharesLogs) return Future.value();
    final record = logsRecord;
    if (record == null) return Future.value();
    final key = jsonEncode(record);
    if (key == _lastLogs) return Future.value();
    _lastLogs = key;
    return _pendingLogs = community.shareLogs(record).catchError((Object e) {
      _lastLogs = null; // try again on the next change
      return null;
    });
  }

  /// Feedback from Settings → Send feedback. Throws [CommunityException]
  /// with a message to show when it can't be sent.
  Future<void> sendFeedback(String text) => community.sendFeedback({
    'text': text.trim(),
    'name': riderName,
    'model': bike?.model,
    'appVersion': appVersion,
  });

  /// The bike models in order of what their riders measure.
  Future<ModelRanking> loadRankings() async {
    final ranking = rankModels(
      await community.modelStats([for (final m in catalog) m.model]),
    );
    if (_hasRankings != ranking.ranked.isNotEmpty) {
      _hasRankings = ranking.ranked.isNotEmpty;
      notifyListeners();
    }
    return ranking;
  }

  /// Whether any model is ranked yet: until then (or offline) Insights
  /// doesn't offer the rankings, so the app never shows an empty or broken
  /// screen. Checked at launch.
  bool get rankingsReady => sharingAvailable && _hasRankings;
  bool _hasRankings = false;

  /// At launch: usage stats as the rider chose, their record shared if it
  /// changed while the app was closed, and whether rankings have data.
  Future<void> startSharing() async {
    if (!sharingAvailable) return;
    await usage.setEnabled(sharesUsage);
    unawaited(_shareResults());
    unawaited(_shareLogs());
    unawaited(loadRankings().then((_) {}, onError: (Object _) {}));
  }

  /// One usage event, sent only when the rider agreed to usage stats.
  void track(String event, [Map<String, Object>? parameters]) {
    if (!sharesUsage) return;
    unawaited(usage.log(event, parameters).catchError((Object _) {}));
  }

  // The app tour.

  bool get tourSeen => _setting(SettingKeys.tourSeen) != null;

  /// A new rider, just past "Your bike", who hasn't seen the tour: riders
  /// who already have refuels (an update, or data restored from their
  /// account) aren't shown it unasked.
  bool get shouldOfferTour => onboardingDone && !tourSeen && refuelCount == 0;

  /// The pointers at Home's buttons (v4.1.4) were shown or skipped.
  bool get pointersSeen => _setting(SettingKeys.pointersSeen) != null;

  Future<void> markPointersSeen() async {
    if (pointersSeen) return;
    await _put(SettingKeys.pointersSeen, 'yes');
    await load();
  }

  /// Finished or skipped: not offered again (Settings can replay it).
  Future<void> markTourSeen() async {
    if (tourSeen) return;
    await _put(SettingKeys.tourSeen, 'yes');
    await _changed();
  }

  // Phone notifications.

  /// On unless the rider turned them off.
  bool get phoneRemindersOn => _setting(SettingKeys.phoneReminders) != 'off';

  /// Whether Android lets MeraBiKE notify; refreshed by [refreshNotifyAllowed].
  bool notifyAllowed = false;

  Future<void> refreshNotifyAllowed() async {
    final allowed = await notifier.allowed();
    if (allowed == notifyAllowed) return;
    notifyAllowed = allowed;
    notifyListeners();
  }

  /// Turning them on asks Android for permission when it's needed.
  Future<void> setPhoneReminders(bool on) async {
    await _put(SettingKeys.phoneReminders, on ? null : 'off');
    if (on && !await notifier.allowed()) {
      await _put(SettingKeys.notificationsAsked, 'yes');
      await notifier.askPermission();
    }
    notifyAllowed = await notifier.allowed();
    await _changed();
  }

  /// Whether Android's notification permission has been asked for.
  bool get notificationsAsked =>
      _setting(SettingKeys.notificationsAsked) != null;

  /// "Allow notifications": Android's question the first time; after the
  /// rider declined, the phone's settings page (Android stops asking).
  Future<void> allowNotifications() async {
    if (notificationsAsked) {
      await notifier.openPhoneSettings();
      return;
    }
    await _put(SettingKeys.notificationsAsked, 'yes');
    notifyAllowed = await notifier.askPermission();
    await _changed();
  }

  /// Called after the rider sets something to be reminded about: asks for
  /// the permission once, at a moment it makes sense.
  Future<void> askNotificationsOnce() async {
    if (!notifier.available ||
        !phoneRemindersOn ||
        _setting(SettingKeys.notificationsAsked) != null) {
      return;
    }
    if (await notifier.allowed()) {
      notifyAllowed = true;
      return;
    }
    await _put(SettingKeys.notificationsAsked, 'yes');
    notifyAllowed = await notifier.askPermission();
    await _changed();
  }

  /// What to notify about from now on; empty when they're off.
  List<PhoneNotice> get noticePlan {
    if (!phoneRemindersOn || analysis == null) return const [];
    final now = today;
    return planNotices(
      reminders: reminders,
      care: careStatusList,
      hasRefuelsThisMonth: log.fills.any(
        (e) => e.date.year == now.year && e.date.month == now.month,
      ),
      now: now,
    );
  }

  // Progress: milestones, discoveries, the monthly report.

  List<Milestone> get milestoneList => analysis == null
      ? const []
      : milestones(
          log: log,
          analysis: analysis!,
          care: careRecords,
          today: today,
        );

  /// Milestones celebrated already. Before the first one is celebrated on
  /// this install, everything already earned counts as seen, so an update
  /// never opens with a flood of old news.
  Set<MilestoneKind>? _seen;

  /// Milestones earned but not celebrated yet, oldest first.
  List<Milestone> get newMilestones {
    final seen = _seen;
    if (seen == null) return const [];
    return [
      for (final m in milestoneList)
        if (m.achieved && !seen.contains(m.kind)) m,
    ];
  }

  Future<void> markMilestonesSeen() async {
    final fresh = newMilestones;
    if (fresh.isEmpty) return;
    _seen = {...?_seen, for (final m in fresh) m.kind};
    await _repo.setSetting(
      SettingKeys.milestonesSeen,
      [for (final kind in _seen!) kind.name].join(','),
    );
    await _changed();
  }

  void _loadSeen() {
    final stored = _setting(SettingKeys.milestonesSeen);
    if (stored != null) {
      final names = MilestoneKind.values.asNameMap();
      _seen = {for (final name in stored.split(',')) ?names[name]};
    } else if (analysis != null) {
      _seen = {
        for (final m in milestoneList)
          if (m.achieved) m.kind,
      };
    }
  }

  /// Today's small fact from the log, if there is one.
  /// Today's fact for Home. Not this month's spend: money lives in
  /// Insights (owner, Dec 2026: no repeats).
  Discovery? get discovery => analysis == null
      ? null
      : discoveryOfTheDay([
          for (final d in discoveries(log, analysis!, today))
            if (d is! MonthSoFar) d,
        ], today);

  /// The one next-step tip for Home (idea C), when it would help.
  NextStep? get nextStep {
    final analysis = this.analysis;
    final bike = this.bike;
    return analysis == null || bike == null
        ? null
        : nextStepFor(analysis, bike, checkpointLevel);
  }

  MonthReport? monthReportFor(int year, int month) =>
      analysis == null ? null : monthReport(log, analysis!, year, month);

  /// Last month's report, offered on Home in the first ten days of a month
  /// until the rider closes it.
  MonthReport? get pendingReport {
    if (today.day > 10) return null;
    final last = DateTime(today.year, today.month - 1);
    final key = '${last.year}-${last.month.toString().padLeft(2, '0')}';
    if (_setting(SettingKeys.reportSeen) == key) return null;
    return monthReportFor(last.year, last.month);
  }

  Future<void> dismissReport(MonthReport report) async {
    await _repo.setSetting(
      SettingKeys.reportSeen,
      '${report.year}-${report.month.toString().padLeft(2, '0')}',
    );
    await _changed();
  }

  double get spendThisMonth => [
    for (final r in log.fills)
      if (r.date.year == today.year && r.date.month == today.month) r.amount,
  ].fold(0.0, (a, b) => a + b);

  double? get averagePrice => averagePricePaid(log, today);

  RefuelEntry? get lastRefuel => log.fills.lastOrNull;

  /// Amounts for the quick-pick chips on Log refuel.
  List<int> get quickPickAmounts => quickAmounts(log);

  Future<void> saveReminders(ReminderSettings settings) async {
    await _put(SettingKeys.serviceEveryKm, settings.serviceEveryKm?.toString());
    await _put(
      SettingKeys.serviceEveryDays,
      settings.serviceEveryDays?.toString(),
    );
    await _put(SettingKeys.insuranceExpiry, _isoDay(settings.insuranceExpiry));
    await _put(SettingKeys.pucExpiry, _isoDay(settings.pucExpiry));
    await _changed();
    track('reminders_saved');
  }

  // Account.

  bool get cloudAvailable => cloud.isAvailable;
  String? get phoneNumber => cloud.phoneNumber;
  bool get signedIn => phoneNumber != null;

  DateTime? _lastCloudSave;
  String? _cloudError;
  SyncConflict? _conflict;
  Future<void>? _pendingUpload;
  StreamSubscription<String?>? _accountChanges;

  /// One sign-in sync per signed-in number, shared by everyone who asks.
  String? _syncNumber;
  Future<SignInOutcome>? _syncRun;

  /// True once this phone and the account are known to hold the same data.
  /// Until then nothing is uploaded, so an account's data is never
  /// overwritten before the rider has seen it.
  bool _inSync = false;

  DateTime? get lastCloudSave => _lastCloudSave;
  String? get cloudError => _cloudError;
  SyncConflict? get syncConflict => _conflict;
  bool get cloudInSync => _inSync;

  /// Only once there is something to lose, and only until dismissed.
  bool get showSignInNudge =>
      cloudAvailable &&
      !signedIn &&
      refuelCount > 0 &&
      _setting(SettingKeys.signInNudgeDismissed) != 'true';

  /// Follows sign-in, including when Android reads the SMS by itself, and
  /// checks a sign-in kept from the last launch against the account.
  void watchAccount() {
    _accountChanges ??= cloud.phoneNumberChanges.listen((number) {
      if (number != null) unawaited(completeSignIn());
      notifyListeners();
    });
    if (signedIn) unawaited(completeSignIn());
  }

  @override
  void dispose() {
    _accountChanges?.cancel();
    super.dispose();
  }

  Future<SendCodeResult> sendCode(String phoneNumber, {int? resendToken}) =>
      cloud.sendCode(phoneNumber, resendToken: resendToken);

  Future<void> confirmCode(String verificationId, String code) =>
      cloud.confirmCode(verificationId, code);

  /// Brings phone and account together after sign-in: restores the account's
  /// data onto an empty phone, uploads a phone's data to a new account, or
  /// asks the rider (see [syncConflict]) when both hold different data.
  /// Runs once per signed-in number; every caller gets the same outcome.
  Future<SignInOutcome> completeSignIn() {
    final number = phoneNumber;
    if (number == null) return Future.value(SignInOutcome.failed);
    final running = _syncRun;
    if (running != null && _syncNumber == number) return running;
    _syncNumber = number;
    return _syncRun = _sync();
  }

  /// After a failed sync (for example, offline at sign-in).
  Future<SignInOutcome> retrySync() {
    _syncRun = null;
    return completeSignIn();
  }

  Future<SignInOutcome> _sync() async {
    _inSync = false;
    try {
      final copy = await cloud.fetch();
      if (copy == null) {
        _inSync = true;
        await _upload();
        return SignInOutcome.uploaded;
      }
      if (log.isEmpty && (bike == null || copy.refuels > 0)) {
        await _restore(copy);
        return SignInOutcome.restored;
      }
      if (log.isEmpty) {
        // A bike set up here, and no refuels on either side: keep this one.
        _inSync = true;
        await _upload();
        return SignInOutcome.uploaded;
      }
      if (_sameData(copy.backupJson)) {
        _inSync = true;
        _cloudError = null;
        notifyListeners();
        return SignInOutcome.upToDate;
      }
      _conflict = SyncConflict(cloud: copy, phoneRefuels: refuelCount);
      notifyListeners();
      return SignInOutcome.conflict;
    } on AccountException catch (e) {
      _cloudError = e.message;
    } on FormatException {
      _cloudError =
          "Your account's data could not be read. Update the app and try "
          'again.';
    }
    notifyListeners();
    return SignInOutcome.failed;
  }

  /// The rider's answer to [syncConflict].
  Future<void> resolveConflict({required bool useAccount}) async {
    final conflict = _conflict;
    if (conflict == null) return;
    _conflict = null;
    if (useAccount) {
      await _restore(conflict.cloud);
    } else {
      _inSync = true;
      await _upload();
    }
  }

  Future<void> signOut() async {
    // A shared record belongs to the signed-in id: take it down first, and
    // share it again under this phone's own id afterwards, so the rider
    // doesn't count twice.
    final resharing = sharesResults && sharingAvailable;
    if (resharing) await _withdrawShared();
    await cloud.signOut();
    if (resharing) unawaited(_shareResults());
    _inSync = false;
    _syncRun = null;
    _syncNumber = null;
    _conflict = null;
    _lastCloudSave = null;
    _cloudError = null;
    notifyListeners();
  }

  Future<void> dismissSignInNudge() async {
    await _repo.setSetting(SettingKeys.signInNudgeDismissed, 'true');
    await load();
  }

  /// Completes when the latest cloud save has finished (tests wait on this).
  Future<void> cloudSaved() => _pendingUpload ?? Future.value();

  Future<void> _restore(CloudCopy copy) async {
    await _repo.replaceAll(decodeBackup(copy.backupJson));
    _seen = null; // restored milestones are not news
    _inSync = true;
    _cloudError = null;
    _lastCloudSave = copy.savedAt;
    await load();
  }

  Future<void> _upload() {
    if (!signedIn || !_inSync) return Future.value();
    return _pendingUpload = cloud
        .store(_cloudJson(), refuels: refuelCount)
        .then((_) {
          _lastCloudSave = today;
          _cloudError = null;
        })
        .catchError((Object e) {
          _cloudError = e is AccountException ? e.message : '$e';
        })
        .whenComplete(notifyListeners);
  }

  Backup get _backup => Backup(
    bike: bike,
    log: log,
    decisions: _data.decisions,
    settings: _data.settings,
    care: careRecords,
  );

  String _cloudJson() =>
      encodeBackup(_backup, exportedAt: today, compact: true);

  /// Settings that only remember what the screens showed: a difference in
  /// these alone is not "different data".
  static const _screenStateKeys = {
    SettingKeys.milestonesSeen,
    SettingKeys.reportSeen,
    SettingKeys.signInNudgeDismissed,
    SettingKeys.themeMode,
    SettingKeys.phoneReminders,
    SettingKeys.notificationsAsked,
    SettingKeys.tourSeen,
    // Consent is given on this phone, for this phone.
    SettingKeys.shareResults,
    SettingKeys.shareUsage,
    SettingKeys.riderName,
    SettingKeys.sharingAsked,
    SettingKeys.shareLogs,
    SettingKeys.pointersSeen,
  };

  /// Same data, ignoring when each copy was made, the order of keys, the
  /// file version that wrote it, and screen-state settings. The other copy
  /// is read and written again in today's format, so a copy saved by an
  /// older version compares equal when nothing really changed.
  bool _sameData(String otherJson) {
    String content(Backup backup) {
      final normal = Backup(
        bike: backup.bike,
        log: backup.log,
        decisions: backup.decisions,
        settings: {
          for (final MapEntry(:key, :value) in backup.settings.entries)
            if (!_screenStateKeys.contains(key)) key: value,
        },
        care: backup.care,
      );
      final map = Map<String, Object?>.of(
        jsonDecode(encodeBackup(normal, exportedAt: DateTime(2000)))
            as Map<String, Object?>,
      )..remove('exportedAt');
      return jsonEncode(_sortedKeys(map));
    }

    return content(decodeBackup(otherJson)) == content(_backup);
  }

  // Loading and changing the log.

  Future<void> load() async {
    _data = await _repo.load();
    final stored = _data.bike;
    final bike = _bike = stored == null
        ? null
        : withCatalogModel(stored, catalog);
    _analysis = bike == null
        ? null
        : analyzeLog(_data.log, bike, decisions: _data.decisions);
    if (_seen == null || _setting(SettingKeys.milestonesSeen) != null) {
      _loadSeen();
    }
    notifyListeners();
  }

  /// The rider's bike, and the gauge level they refuel at. Saving the first
  /// bike finishes the first run.
  Future<void> saveBike(Bike bike, {AnchorLevel? checkpoint}) async {
    await _repo.saveBike(bike);
    if (checkpoint != null) {
      await _repo.setSetting(SettingKeys.checkpointLevel, checkpoint.key);
    }
    await _changed();
  }

  Future<RefuelOutcome> addRefuel(RefuelEntry entry) async {
    final previous = latestResult;
    final id = '${await _repo.insertEntry(entry)}';
    await _rememberFill(entry);
    await _changed();
    final result = analysis?.chains
        .where((c) => c.end?.id == id && c.kmpl != null)
        .firstOrNull;
    if (result != null) {
      track('refuel_logged', {'kind': 'result'});
      track('result_shown', {
        'accuracy': result.confidence.name,
        'unusual': result.status == ChainStatus.flagged ? 'yes' : 'no',
      });
      return NewResult(chain: result, previous: previous);
    }
    if (analysis?.openChain?.start.id == id) {
      track('refuel_logged', {'kind': 'checkpoint'});
      return const MeasuringStarted();
    }
    track('refuel_logged', {'kind': 'top_up'});
    return const RefuelSaved();
  }

  /// Puts a forgotten refuel inside [chain], in date order.
  Future<void> addMissedRefuel(Chain chain, RefuelEntry entry) async {
    await _repo.insertEntry(
      entry,
      index: missedRefuelIndex(log, chain, entry.date),
    );
    await _changed();
  }

  Future<void> addService(ServiceEvent service) async {
    await _repo.insertEntry(service);
    await _changed();
    track('service_logged');
  }

  Future<void> updateEntry(LogEntry entry) async {
    await _repo.updateEntry(entry);
    if (entry is RefuelEntry) await _rememberFill(entry);
    await _changed();
  }

  Future<void> deleteEntry(String id) async {
    await _repo.deleteEntry(id);
    await _changed();
  }

  Future<void> decide(Chain chain, ChainDecisionKind kind) async {
    await _repo.saveDecision(
      ChainDecision(
        startEntryId: chain.start.id,
        endEntryId: chain.end!.id,
        kind: kind,
      ),
    );
    await _changed();
  }

  Future<void> undoDecision(Chain chain) async {
    await _repo.clearDecision(chain.start.id, chain.end!.id);
    await _changed();
  }

  /// A file copy, for riders who want one (Settings → Advanced).
  String exportJson(DateTime now) => encodeBackup(_backup, exportedAt: now);

  /// Replaces all data with a backup file. Throws [FormatException] (and
  /// changes nothing) if the file is not a valid backup.
  Future<void> importJson(String text) async {
    await _repo.replaceAll(decodeBackup(text));
    _seen = null; // imported milestones are not news
    await _changed();
  }

  /// Saved locally first; the cloud copy follows without holding up the
  /// screen (Firestore sends it when the phone is online).
  Future<void> _changed() async {
    await load();
    unawaited(_upload());
    unawaited(_shareResults());
    unawaited(_shareLogs());
  }

  Future<void> _rememberFill(RefuelEntry entry) async {
    if (entry.isReading) return; // A reading holds no price or fuel type.
    await _repo.setSetting(
      SettingKeys.lastPricePerLitre,
      '${entry.pricePerLitre}',
    );
    final grade = entry.grade;
    if (grade != null) {
      await _repo.setSetting(SettingKeys.lastFuelGrade, grade.name);
    }
  }

  Future<void> _put(String key, String? value) =>
      value == null ? _repo.removeSetting(key) : _repo.setSetting(key, value);
}

/// [json] with every map's keys in sorted order; lists keep their order.
Object? _sortedKeys(Object? json) => switch (json) {
  final Map<String, Object?> map => {
    for (final key in map.keys.toList()..sort()) key: _sortedKeys(map[key]),
  },
  final List<Object?> list => [for (final item in list) _sortedKeys(item)],
  _ => json,
};

String? _nonEmpty(String? s) => s == null || s.isEmpty ? null : s;

String? _isoDay(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';

/// Makes the [AppState] available to every screen.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  /// Rebuilds the caller when the state changes.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For callbacks and lifecycle methods: no rebuild dependency.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
