/// What a rider shares when they choose to, and how bike models are ranked
/// from what riders share. Pure Dart: the cloud side is
/// lib/data/community.dart.
///
/// Sharing is off until the rider says yes. A rider's record holds the name
/// they chose, their bike model and their mileage: no phone number, no
/// location, no amounts paid.
library;

import 'analysis.dart';
import 'chain.dart';
import 'models.dart';

/// A shared record keeps only the latest results.
const sharedResultsLimit = 30;

/// A model is ranked once this many riders share a "Good" estimate or better.
const rankMinRiders = 10;

/// One finished measurement, as shared.
class SharedResult {
  const SharedResult({
    required this.month,
    required this.kmpl,
    required this.low,
    required this.high,
    required this.litres,
    required this.grade,
  });

  /// "2026-11": the month it finished, never the day.
  final String month;
  final double kmpl;
  final double low;

  /// Null when the range has no upper end (very little fuel measured).
  final double? high;
  final double litres;

  /// The fuel type, when every counted fill had the same one.
  final FuelGrade? grade;

  Map<String, Object?> toJson() => {
    'month': month,
    'kmpl': _round(kmpl),
    'low': _round(low),
    'high': high == null ? null : _round(high!),
    'litres': _round(litres),
    'grade': grade?.name,
  };
}

/// Everything one rider shares, kept as one record that each change
/// replaces.
class CommunityRecord {
  const CommunityRecord({
    required this.name,
    required this.model,
    required this.listed,
    required this.kmpl,
    required this.low,
    required this.high,
    required this.litres,
    required this.refuels,
    required this.results,
  });

  /// The name the rider chose to be announced by.
  final String name;
  final String model;

  /// True for a bike from the catalog: only those are ranked, since
  /// free-typed names don't group reliably.
  final bool listed;

  /// The rider's current estimate since their last service.
  final double kmpl;
  final double low;
  final double? high;
  final double litres;
  final int refuels;
  final List<SharedResult> results;

  /// Counts towards its model's ranking: a listed bike, measured at least
  /// "Good" (a range within ±20% of the estimate).
  bool get ranks =>
      listed &&
      high != null &&
      Confidence.forSpread((high! - low) / 2 / kmpl).index >=
          Confidence.medium.index;

  Map<String, Object?> toJson() => {
    'name': name,
    'model': model,
    'listed': listed,
    'kmpl': _round(kmpl),
    'low': _round(low),
    'high': high == null ? null : _round(high!),
    'litres': _round(litres),
    'ranks': ranks,
    'refuels': refuels,
    'results': [for (final r in results) r.toJson()],
  };
}

/// The rider's record, or null while there is nothing to share yet (no
/// result since the last service).
CommunityRecord? communityRecord({
  required String name,
  required String model,
  required bool listed,
  required LogAnalysis analysis,
  required List<LogEntry> log,
}) {
  final current = analysis.current;
  if (current == null) return null;
  final band = current.band;
  final finished = [
    for (final period in analysis.periods)
      for (final chain in period.chains)
        if (chain.countsTowardEstimate) chain,
  ];
  final latest = finished.length > sharedResultsLimit
      ? finished.sublist(finished.length - sharedResultsLimit)
      : finished;
  return CommunityRecord(
    name: name,
    model: model,
    listed: listed,
    kmpl: current.kmpl,
    low: band.low,
    high: band.high,
    litres: current.litres,
    refuels: log.whereType<RefuelEntry>().length,
    results: [for (final chain in latest) _shared(chain)],
  );
}

SharedResult _shared(Chain chain) {
  final end = chain.end!.date;
  final grades = {for (final fill in chain.countedFills) fill.grade};
  return SharedResult(
    month: '${end.year}-${end.month.toString().padLeft(2, '0')}',
    kmpl: chain.kmpl!,
    low: chain.band!.low,
    high: chain.band!.high,
    litres: chain.litres,
    grade: grades.length == 1 ? grades.single : null,
  );
}

/// What riders of one model share, averaged: each rider counts once,
/// however much they log.
class ModelStats {
  const ModelStats({
    required this.model,
    required this.riders,
    required this.averageLow,
    required this.averageHigh,
    required this.averageKmpl,
  });

  final String model;
  final int riders;

  /// Null when no rider of this model ranks yet.
  final double? averageLow;
  final double? averageHigh;
  final double? averageKmpl;
}

/// Bike models in order of real mileage, and the ones still waiting for
/// enough riders.
class ModelRanking {
  const ModelRanking({required this.ranked, required this.waiting});

  /// Highest average km/L first.
  final List<ModelStats> ranked;

  /// Fewer than [rankMinRiders] riders so far: most riders first.
  final List<ModelStats> waiting;
}

ModelRanking rankModels(List<ModelStats> stats) {
  final ranked = [
    for (final s in stats)
      if (s.riders >= rankMinRiders && s.averageKmpl != null) s,
  ]..sort((a, b) => b.averageKmpl!.compareTo(a.averageKmpl!));
  final waiting =
      [
        for (final s in stats)
          if (!ranked.contains(s)) s,
      ]..sort((a, b) {
        final byRiders = b.riders.compareTo(a.riders);
        return byRiders != 0 ? byRiders : a.model.compareTo(b.model);
      });
  return ModelRanking(ranked: ranked, waiting: waiting);
}

/// One decimal is all a range needs, and keeps records small.
double _round(double value) => (value * 10).roundToDouble() / 10;
