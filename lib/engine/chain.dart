/// Engine outputs. Chains are computed from the log on demand, never stored.
library;

import 'dart:math' as math;

import 'gauge.dart';
import 'models.dart';

/// How a reading pins the tank level.
enum AnchorKind {
  /// Gauge bars read BEFORE filling.
  prefill,

  /// Filled to the neck: known AFTER filling.
  full,
}

/// The rider's usual refuel level ("when it drops to 1 bar", or "I fill the
/// tank full"). Readings at it are taken as "just dropped" by default.
class AnchorLevel {
  const AnchorLevel.full() : kind = AnchorKind.full, bars = null;
  const AnchorLevel.bars(int this.bars) : kind = AnchorKind.prefill;

  final AnchorKind kind;

  /// Bars read before filling; null for [AnchorKind.full].
  final int? bars;

  /// For storing the rider's level: "full" or "bars:1".
  String get key => kind == AnchorKind.full ? 'full' : 'bars:$bars';

  /// Reads [key]'s format; null if it isn't one.
  static AnchorLevel? parse(String? key) {
    if (key == 'full') return const AnchorLevel.full();
    final bars = key != null && key.startsWith('bars:')
        ? int.tryParse(key.substring(5))
        : null;
    return bars == null || bars < 0 ? null : AnchorLevel.bars(bars);
  }

  @override
  bool operator ==(Object other) =>
      other is AnchorLevel && other.kind == kind && other.bars == bars;

  @override
  int get hashCode => Object.hash(kind, bars);

  @override
  String toString() => switch (kind) {
    AnchorKind.full => 'Full',
    AnchorKind.prefill => bars == 1 ? '1 bar' : '$bars bars',
  };
}

/// Half the range's width ÷ the estimate, for [litres] burned ± [u]:
/// u·L ÷ (L² − u²). It doesn't depend on the distance. Null when L ≤ u (the
/// range has no top).
double? relativeSpread(double litres, double u) =>
    litres > u ? u * litres / (litres * litres - u * u) : null;

/// The litres a result needs for its spread to reach [spread] with
/// uncertainty [u]: the root of spread·L² − u·L − spread·u² = 0.
double litresForSpread(double spread, double u) =>
    u * (1 + math.sqrt(1 + 4 * spread * spread)) / (2 * spread);

/// How much to trust a result: from how wide its range is next to the
/// estimate (owner, Dec 2026).
enum Confidence {
  low,
  medium,
  high;

  /// Half-width ÷ estimate up to this: Good.
  static const double goodSpread = 0.20;

  /// Half-width ÷ estimate up to this: Very good.
  static const double veryGoodSpread = 0.10;

  /// ≤ 10% Very good, ≤ 20% Good, else (or unbounded) Rough.
  static Confidence forSpread(double? spread) {
    if (spread == null || spread > goodSpread) return Confidence.low;
    if (spread > veryGoodSpread) return Confidence.medium;
    return Confidence.high;
  }

  /// "Precision" (1 ÷ spread), the scale the accuracy meters fill along:
  /// 5 at Good, 10 at Very good. 0 when unbounded.
  static double precision(double? spread) =>
      spread == null ? 0 : (spread <= 0 ? double.infinity : 1 / spread);
}

/// The km/L range a result could really be, given the uncertainty U.
class KmplBand {
  const KmplBand({required this.low, required this.high});

  /// low = distance ÷ (litres + U), high = distance ÷ (litres − U).
  factory KmplBand.from({
    required int distanceKm,
    required double litres,
    required double uncertaintyLitres,
  }) => KmplBand(
    low: distanceKm / (litres + uncertaintyLitres),
    high: litres > uncertaintyLitres
        ? distanceKm / (litres - uncertaintyLitres)
        : null,
  );

  final double low;

  /// Null when litres ≤ U: too little fuel to bound the top.
  final double? high;

  /// True when the two ranges share no value.
  bool isAbove(double kmpl) => low > kmpl;
  bool isBelow(double kmpl) => high != null && high! < kmpl;
}

/// Where a closed chain's range sits against what is expected.
enum Plausibility {
  inRange,

  /// Wholly too low: a refuel logged twice or with a wrong amount, a misread
  /// gauge, or the bike really is using more fuel.
  belowRange,

  /// Wholly too high: usually a missed refuel.
  aboveRange,
}

/// What an unusual result was compared with.
enum FlagBasis {
  /// The bike model's expected km/L range.
  bikeModel,

  /// The rider's own mileage (at Very good accuracy) before this result.
  ownMileage,
}

enum ChainStatus {
  /// Waiting for the next anchor.
  open,

  /// Has a result that counts toward the estimate: in range, or out of range
  /// and accepted by the user.
  closed,

  /// Has a result outside what is expected; waiting for the user.
  flagged,

  /// Has a result, but the user discarded it.
  discarded,

  /// Ended without a result. See [Chain.breakReason].
  broken,
}

/// Why a chain ended without a result.
enum BreakReason {
  /// A service event ended it.
  service,

  /// The closing anchor's odometer is not above the start anchor's.
  odometerNotIncreasing,

  /// The fuel burned came out at zero or less (a misread gauge or a wrong
  /// amount), so km/L is undefined.
  noFuelBurned,
}

/// A run of refuels from one anchor to the next.
class Chain {
  Chain({
    required this.status,
    required this.start,
    required this.startReading,
    required this.end,
    this.endReading,
    required List<RefuelEntry> refuels,
    required List<RefuelEntry> countedFills,
    required this.addedLitres,
    required this.litres,
    required this.distanceKm,
    required this.uncertaintyLitres,
    this.kmpl,
    this.band,
    this.plausibility,
    this.flagBasis,
    this.decision,
    this.breakReason,
    this.brokenBy,
  }) : refuels = List.unmodifiable(refuels),
       countedFills = List.unmodifiable(countedFills);

  final ChainStatus status;

  /// The anchor that opened the chain.
  final RefuelEntry start;
  final TankReading startReading;

  /// The anchor that closed it; null while open, or when broken by a
  /// service.
  final RefuelEntry? end;
  final TankReading? endReading;

  /// Every refuel in the chain, in log order, including both anchors.
  final List<RefuelEntry> refuels;

  /// The fills between the two known moments: a bars (or ran-out) start's
  /// own fill counts, a FULL start's doesn't; a FULL end's fill counts, a
  /// bars end's doesn't (it starts the next chain).
  final List<RefuelEntry> countedFills;

  /// Litres of [countedFills].
  final double addedLitres;

  /// Fuel burned: [addedLitres] + start level − end level, once the chain
  /// has an end. For open chains and chains broken by a service: the litres
  /// added so far.
  final double litres;

  /// End odometer − start odometer. For open and broken chains: the distance
  /// up to the latest odometer reading inside the chain.
  final int? distanceKm;

  /// √(U_start² + U_end²) once there is an end; the start's U before.
  final double uncertaintyLitres;

  /// distance ÷ litres. Set only for closed, flagged and discarded chains, as
  /// are [band] and [plausibility].
  final double? kmpl;
  final KmplBand? band;
  final Plausibility? plausibility;

  /// Set for out-of-range results.
  final FlagBasis? flagBasis;

  /// The user's decision that applied, if any.
  final ChainDecisionKind? decision;

  /// Set only for broken chains, as is [brokenBy].
  final BreakReason? breakReason;

  /// The entry that ended a broken chain: the service, or the closing anchor
  /// with the bad reading.
  final LogEntry? brokenBy;

  /// Chains are identified by their start anchor.
  String get id => start.id;

  /// Half-width ÷ estimate; null without a bounded result.
  double? get spread =>
      band == null ? null : relativeSpread(litres, uncertaintyLitres);

  Confidence get confidence => Confidence.forSpread(spread);

  /// The spread this chain would have if it ended now at a reading of
  /// [endUncertainty] at the same level it started from. For open chains.
  double? projectedSpread(double endUncertainty) => relativeSpread(
    addedLitres,
    math.sqrt(
      startReading.uncertaintyLitres * startReading.uncertaintyLitres +
          endUncertainty * endUncertainty,
    ),
  );

  bool get countsTowardEstimate => status == ChainStatus.closed;
}
