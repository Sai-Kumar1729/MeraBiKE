/// Milestones: earned only by real entries in the log, never given away.
/// Each has the date it was reached, or how far along the rider is.
library;

import 'analysis.dart';
import 'care.dart';
import 'chain.dart';
import 'estimate.dart';
import 'models.dart';

enum MilestoneKind {
  firstRefuel,
  firstCheckpoint,
  firstResult,
  fiveRefuels,
  firstCare,
  firstMonth,
  veryGoodAccuracy,
  thousandKm,
  twentyFiveRefuels,
  sixMonths,
}

class Milestone {
  const Milestone({
    required this.kind,
    required this.achievedOn,
    required this.progress,
  });

  final MilestoneKind kind;

  /// When it was reached; null if not yet.
  final DateTime? achievedOn;

  /// 0 to 1; 1 once reached.
  final double progress;

  bool get achieved => achievedOn != null;
}

/// Tracked distance needed for [MilestoneKind.thousandKm].
const milestoneKm = 1000;

/// Every milestone, in [MilestoneKind] order.
List<Milestone> milestones({
  required List<LogEntry> log,
  required LogAnalysis analysis,
  required List<CareRecord> care,
  required DateTime today,
}) {
  final refuels = log.whereType<RefuelEntry>().toList();
  Milestone count(MilestoneKind kind, int n) => Milestone(
    kind: kind,
    achievedOn: refuels.length >= n ? refuels[n - 1].date : null,
    progress: (refuels.length / n).clamp(0.0, 1.0),
  );
  Milestone once(MilestoneKind kind, DateTime? on) =>
      Milestone(kind: kind, achievedOn: on, progress: on == null ? 0 : 1);

  final firstEntry = log.isEmpty ? null : _earliest(log.map((e) => e.date));

  return [
    count(MilestoneKind.firstRefuel, 1),
    once(
      MilestoneKind.firstCheckpoint,
      refuels.where((r) => r.isAnchor).firstOrNull?.date,
    ),
    once(
      MilestoneKind.firstResult,
      analysis.chains.where((c) => c.kmpl != null).firstOrNull?.end?.date,
    ),
    count(MilestoneKind.fiveRefuels, 5),
    once(
      MilestoneKind.firstCare,
      _earliest([
        for (final s in log.whereType<ServiceEvent>()) s.date,
        for (final r in care) r.date,
      ]),
    ),
    _firstMonth(refuels, today),
    _veryGood(analysis),
    _distance(log, analysis),
    count(MilestoneKind.twentyFiveRefuels, 25),
    _sixMonths(firstEntry, today),
  ];
}

/// The first calendar month with a refuel has ended: its report is ready.
Milestone _firstMonth(List<RefuelEntry> refuels, DateTime today) {
  final first = _earliest(refuels.map((r) => r.date));
  if (first == null) {
    return const Milestone(
      kind: MilestoneKind.firstMonth,
      achievedOn: null,
      progress: 0,
    );
  }
  final monthStart = DateTime(first.year, first.month);
  final nextMonth = DateTime(first.year, first.month + 1);
  final reached = !_day(today).isBefore(nextMonth);
  final span = nextMonth.difference(monthStart).inHours;
  final gone = _day(today).difference(monthStart).inHours;
  return Milestone(
    kind: MilestoneKind.firstMonth,
    achievedOn: reached ? nextMonth : null,
    progress: reached ? 1 : (gone / span).clamp(0.0, 1.0),
  );
}

/// The mileage since a service reaches Very good accuracy for the first
/// time. Progress: how close the best period has come (on the precision
/// scale, 10 = Very good).
Milestone _veryGood(LogAnalysis analysis) {
  var best = 0.0;
  for (final period in analysis.periods) {
    for (var i = 0; i < period.chains.length; i++) {
      final chain = period.chains[i];
      if (!chain.countsTowardEstimate) continue;
      final estimate = overallEstimate(period.chains.sublist(0, i + 1))!;
      if (estimate.confidence == Confidence.high) {
        return Milestone(
          kind: MilestoneKind.veryGoodAccuracy,
          achievedOn: chain.end!.date,
          progress: 1,
        );
      }
      final precision = Confidence.precision(estimate.spread);
      if (precision > best) best = precision;
    }
  }
  return Milestone(
    kind: MilestoneKind.veryGoodAccuracy,
    achievedOn: null,
    progress: (best / Confidence.precision(Confidence.veryGoodSpread)).clamp(
      0.0,
      1.0,
    ),
  );
}

/// [milestoneKm] ridden between the first and a later odometer reading
/// (rollovers corrected).
Milestone _distance(List<LogEntry> log, LogAnalysis analysis) {
  int? first;
  var furthest = 0;
  for (final entry in log) {
    final odo = analysis.correctedOdometer(entry);
    if (odo == null) continue;
    first ??= odo;
    final ridden = odo - first;
    if (ridden >= milestoneKm) {
      return Milestone(
        kind: MilestoneKind.thousandKm,
        achievedOn: entry.date,
        progress: 1,
      );
    }
    if (ridden > furthest) furthest = ridden;
  }
  return Milestone(
    kind: MilestoneKind.thousandKm,
    achievedOn: null,
    progress: (furthest / milestoneKm).clamp(0.0, 1.0),
  );
}

Milestone _sixMonths(DateTime? first, DateTime today) {
  if (first == null) {
    return const Milestone(
      kind: MilestoneKind.sixMonths,
      achievedOn: null,
      progress: 0,
    );
  }
  final start = _day(first);
  final due = DateTime(start.year, start.month + 6, start.day);
  final reached = !_day(today).isBefore(due);
  return Milestone(
    kind: MilestoneKind.sixMonths,
    achievedOn: reached ? due : null,
    progress: reached
        ? 1
        : (_day(today).difference(start).inDays / due.difference(start).inDays)
              .clamp(0.0, 1.0),
  );
}

DateTime? _earliest(Iterable<DateTime> dates) {
  DateTime? first;
  for (final d in dates) {
    if (first == null || d.isBefore(first)) first = d;
  }
  return first;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
