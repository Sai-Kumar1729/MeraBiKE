import 'package:mera_bike/data/community.dart';
import 'package:mera_bike/engine/engine.dart';

/// Stands in for Firestore's `community` collection.
class FakeCommunity implements CommunityService {
  FakeCommunity({this.isAvailable = false});

  @override
  final bool isAvailable;

  /// The rider's shared record, as last sent; null once withdrawn.
  Map<String, Object?>? shared;
  int shares = 0;
  int withdrawals = 0;

  /// What other riders shared, by model.
  List<ModelStats> stats = const [];

  /// The rider's collected logs, as last sent; null once withdrawn.
  Map<String, Object?>? logs;
  int logShares = 0;

  /// Feedback sent, oldest first.
  final List<Map<String, Object?>> feedback = [];

  @override
  Future<void> shareLogs(Map<String, Object?> record) async {
    logs = record;
    logShares++;
  }

  @override
  Future<void> withdrawLogs() async => logs = null;

  @override
  Future<void> sendFeedback(Map<String, Object?> feedback) async =>
      this.feedback.add(feedback);

  @override
  Future<void> share(Map<String, Object?> record) async {
    shared = record;
    shares++;
  }

  @override
  Future<void> withdraw() async {
    shared = null;
    withdrawals++;
  }

  @override
  Future<List<ModelStats>> modelStats(List<String> models) async => [
    for (final model in models)
      stats.where((s) => s.model == model).firstOrNull ??
          ModelStats(
            model: model,
            riders: 0,
            averageLow: null,
            averageHigh: null,
            averageKmpl: null,
          ),
  ];
}

/// Stands in for Google Analytics: records events while enabled.
class FakeUsageStats implements UsageStats {
  FakeUsageStats({this.isAvailable = false});

  @override
  final bool isAvailable;

  bool enabled = false;
  int resets = 0;
  final List<(String, Map<String, Object>?)> events = [];

  @override
  Future<void> setEnabled(bool enabled) async => this.enabled = enabled;

  @override
  Future<void> log(String event, [Map<String, Object>? parameters]) async {
    if (enabled) events.add((event, parameters));
  }

  @override
  Future<void> reset() async => resets++;
}
