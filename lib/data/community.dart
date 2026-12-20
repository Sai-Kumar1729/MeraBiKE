/// What riders choose to share, and the bike rankings built from it. The
/// app uses these interfaces only, never Firebase directly, like
/// [CloudAccount] in cloud_account.dart.
library;

import '../engine/engine.dart' show ModelStats;

/// Shared mileage records and the bike-model rankings.
abstract interface class CommunityService {
  /// False when this build has no cloud set up; sharing is then hidden.
  bool get isAvailable;

  /// Replaces this rider's shared record with [record].
  Future<void> share(Map<String, Object?> record);

  /// Deletes this rider's shared record, if there is one.
  Future<void> withdraw();

  /// Riders who rank, and their averages, for each of [models].
  Future<List<ModelStats>> modelStats(List<String> models);

  /// Replaces this rider's collected logs (v4.1.4, with their yes).
  Future<void> shareLogs(Map<String, Object?> record);

  /// Deletes this rider's collected logs, if any.
  Future<void> withdrawLogs();

  /// Sends one piece of feedback from Settings.
  Future<void> sendFeedback(Map<String, Object?> feedback);
}

/// App usage stats: which screens riders open and where they stop. Nothing
/// is sent until [setEnabled] turns it on (the rider's choice).
abstract interface class UsageStats {
  bool get isAvailable;

  Future<void> setEnabled(bool enabled);

  /// One event, like "refuel_logged". Ignored while off. Parameters hold
  /// no personal data: no names, amounts, readings or phone numbers.
  Future<void> log(String event, [Map<String, Object>? parameters]);

  /// Forgets this phone's usage id, after the rider turns sharing off.
  Future<void> reset();
}

/// A sharing or ranking failure, with a message fit to show the rider.
class CommunityException implements Exception {
  const CommunityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// For builds without a cloud project: nothing is shared or ranked.
class NoCommunity implements CommunityService {
  const NoCommunity();

  @override
  bool get isAvailable => false;

  @override
  Future<void> share(Map<String, Object?> record) async {}

  @override
  Future<void> withdraw() async {}

  @override
  Future<List<ModelStats>> modelStats(List<String> models) async => const [];

  @override
  Future<void> shareLogs(Map<String, Object?> record) async {}

  @override
  Future<void> withdrawLogs() async {}

  @override
  Future<void> sendFeedback(Map<String, Object?> feedback) async {}
}

class NoUsageStats implements UsageStats {
  const NoUsageStats();

  @override
  bool get isAvailable => false;

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<void> log(String event, [Map<String, Object>? parameters]) async {}

  @override
  Future<void> reset() async {}
}
