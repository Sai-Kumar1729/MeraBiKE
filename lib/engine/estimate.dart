/// The overall estimate across chains.
library;

import 'dart:math' as math;

import 'chain.dart';

/// The litres-weighted average of accepted chains. Weighting each chain's
/// km/L by its litres is the same as Σdistance ÷ Σlitres.
class OverallEstimate {
  const OverallEstimate({
    required this.chains,
    required this.distanceKm,
    required this.litres,
    required this.uncertaintyLitres,
  });

  /// The accepted chains behind this estimate.
  final List<Chain> chains;
  final int distanceKm;

  /// Fuel burned, summed over the chains.
  final double litres;

  /// Combined U. Back-to-back chains share their middle readings, so those
  /// levels and their errors cancel: each unbroken run of chains keeps only
  /// its first start and last end reading, √(U_first² + U_last²).
  /// Independent runs combine as √ΣU².
  final double uncertaintyLitres;

  double get kmpl => distanceKm / litres;

  KmplBand get band => KmplBand.from(
    distanceKm: distanceKm,
    litres: litres,
    uncertaintyLitres: uncertaintyLitres,
  );

  /// Half-width ÷ estimate; null when the range has no top.
  double? get spread => relativeSpread(litres, uncertaintyLitres);

  Confidence get confidence => Confidence.forSpread(spread);
}

/// The estimate over the accepted chains in [chains]; null if there are none.
/// Callers pass one service period's chains, never chains from both sides of
/// a service.
OverallEstimate? overallEstimate(List<Chain> chains) {
  final accepted = chains.where((c) => c.countsTowardEstimate).toList();
  if (accepted.isEmpty) return null;

  var distance = 0;
  var litres = 0.0;
  var uSquaredSum = 0.0;
  double? runStartU;
  double? runEndU;
  Chain? previous;
  for (final chain in accepted) {
    distance += chain.distanceKm!;
    litres += chain.litres;
    final continuesRun = previous != null && previous.end?.id == chain.start.id;
    if (!continuesRun) {
      if (runStartU != null) {
        uSquaredSum += runStartU * runStartU + runEndU! * runEndU;
      }
      runStartU = chain.startReading.uncertaintyLitres;
    }
    runEndU = chain.endReading!.uncertaintyLitres;
    previous = chain;
  }
  uSquaredSum += runStartU! * runStartU + runEndU! * runEndU;
  return OverallEstimate(
    chains: List.unmodifiable(accepted),
    distanceKm: distance,
    litres: litres,
    uncertaintyLitres: math.sqrt(uSquaredSum),
  );
}
