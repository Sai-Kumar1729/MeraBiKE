/// Pure rules behind the logging screens: the rider's usual level, where a
/// missed refuel goes, the rough km-left figure and the one next-step tip.
library;

import 'analysis.dart';
import 'chain.dart';
import 'gauge.dart';
import 'models.dart';

/// Whether a bars reading is at the rider's [usual] level, so "just
/// dropped" is ticked for it by default (the rider can untick it).
bool isUsualLevel({required AnchorLevel usual, required int? gaugeBars}) =>
    usual.kind == AnchorKind.prefill &&
    gaugeBars != null &&
    gaugeBars == usual.bars;

/// What saving a new refuel would do to the measurements.
enum AnchorEffect {
  /// No odometer or no gauge reading: it only adds fuel.
  notPossible,

  /// No chain is open: it starts one.
  startsChain,

  /// It closes the open chain and starts the next.
  closesChain,
}

/// [isAnchor]: the refuel has an odometer and a gauge reading.
AnchorEffect anchorEffect(Chain? openChain, {required bool isAnchor}) {
  if (!isAnchor) return AnchorEffect.notPossible;
  return openChain == null
      ? AnchorEffect.startsChain
      : AnchorEffect.closesChain;
}

/// The chain a missed refuel on [date] most likely belongs to: the last chain
/// that started on or before that day. Null when no chain covers it.
Chain? chainForDate(List<Chain> chains, DateTime date) {
  final day = _day(date);
  Chain? found;
  for (final chain in chains) {
    if (!_day(chain.start.date).isAfter(day)) found = chain;
  }
  return found;
}

/// Where in [log] to insert a missed refuel dated [date] so that it lands
/// inside [chain]: after the chain's last entry on or before that day, but
/// never after its closing anchor (or the entry that broke it).
int missedRefuelIndex(List<LogEntry> log, Chain chain, DateTime date) {
  final candidates = chain.end == null
      ? chain.refuels
      : chain.refuels.sublist(0, chain.refuels.length - 1);
  final day = _day(date);
  var after = candidates.first;
  for (final entry in candidates) {
    if (!_day(entry.date).isAfter(day)) after = entry;
  }
  return log.indexWhere((e) => e.id == after.id) + 1;
}

/// A rough range figure. Approximate by nature: it assumes the gauge is
/// linear and that you ride at your current km/L.
class KmLeftEstimate {
  const KmLeftEstimate({
    required this.kmLeft,
    required this.fuelLitres,
    required this.kmplUsed,
    required this.kmplIsModelGuess,
    required this.litresAtAnchor,
    required this.asOfOdometer,
  });

  final double kmLeft;
  final double fuelLitres;
  final double kmplUsed;

  /// True when there is no estimate yet and the fence's midpoint was used.
  final bool kmplIsModelGuess;

  /// Fuel assumed in the tank at the anchor's reading (see [TankReading]).
  final double litresAtAnchor;

  /// The odometer reading the figure is valid for (the latest in the chain).
  final int asOfOdometer;
}

/// Km left in the tank, from the open chain. Null when no chain is open.
KmLeftEstimate? estimateKmLeft(LogAnalysis analysis, Bike bike) {
  final chain = analysis.openChain;
  if (chain == null) return null;
  final current = analysis.current;
  final kmpl =
      current?.kmpl ?? (bike.expectedKmplMin + bike.expectedKmplMax) / 2;
  final atAnchor = chain.startReading.litres;
  final fuel = (atAnchor + chain.addedLitres - chain.distanceKm! / kmpl).clamp(
    0.0,
    bike.tankLitres,
  );
  final lastRead = chain.refuels.lastWhere((r) => r.odometer != null);
  return KmLeftEstimate(
    kmLeft: fuel * kmpl,
    fuelLitres: fuel,
    kmplUsed: kmpl,
    kmplIsModelGuess: current == null,
    litresAtAnchor: atAnchor,
    asOfOdometer: lastRead.odometer!,
  );
}

/// One plain suggestion for the next refuel (idea C). Shown only when it
/// would clearly help, never as a rule.
enum NextStep {
  /// Filling to the top at the next refuel would lift the measurement in
  /// progress a whole accuracy step above refuelling at the usual level.
  fillToFull,
}

/// The tip for the measurement in progress, or null when none would help:
/// no measurement open, the rider already fills to the top, or a full
/// tank wouldn't lift the accuracy a step (Rough → Good → Very good).
///
/// Conservative: a Full reading also counts its own fill, which only
/// sharpens it further; that is left out here.
NextStep? nextStepFor(LogAnalysis analysis, Bike bike, AnchorLevel usual) {
  final open = analysis.openChain;
  if (open == null || usual.kind == AnchorKind.full) return null;
  final atUsual = Confidence.forSpread(
    open.projectedSpread(usualReadingUncertainty(usual, bike)),
  );
  final atFull = Confidence.forSpread(
    open.projectedSpread(bike.fullUncertaintyLitres),
  );
  return atFull.index > atUsual.index ? NextStep.fillToFull : null;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
