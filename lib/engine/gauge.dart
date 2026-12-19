/// What one gauge reading says about the fuel in the tank.
library;

import 'chain.dart';
import 'models.dart';

/// The fuel in the tank at an anchor's known moment, ± its uncertainty U.
///
/// Without the maker's levels, bars are taken as evenly spaced: one bar =
/// tank ÷ bars ([Bike.barLitres]), the owner's table below. Real gauges are
/// often not linear (makers hide a reserve under the last bar), so when the
/// maker's manual says where the bars drop ([Bike.gaugeLevels]), bar
/// readings use that instead (see [_fromMakerLevels]). Full-to-full
/// measurements could calibrate them later.
///
/// | Reading                         | Litres          | U                  |
/// |---------------------------------|-----------------|--------------------|
/// | just dropped to N ≥ 1 bars      | N × bar         | prefill U (0.5 L)  |
/// | just dropped to 0 bars          | bar ÷ 2         | prefill U (0.5 L)  |
/// | N ≥ 1 bars, any other time      | (N − ½) × bar   | bar ÷ 2            |
/// | 0 bars, any other time          | bar ÷ 4         | bar ÷ 4            |
/// | ran out of fuel                 | 0               | ran-out U (0.2 L)  |
/// | full (read after filling)       | tank            | full U (0.15 L)    |
class TankReading {
  const TankReading({
    required this.litres,
    required this.uncertaintyLitres,
    required this.afterFill,
  });

  /// Null when [refuel] has no gauge reading.
  static TankReading? of(RefuelEntry refuel, Bike bike) {
    final bar = bike.barLitres;
    if (refuel.isFull) {
      return TankReading(
        litres: bike.tankLitres,
        uncertaintyLitres: bike.fullUncertaintyLitres,
        afterFill: true,
      );
    }
    if (refuel.ranOut) {
      return TankReading(
        litres: 0,
        uncertaintyLitres: bike.ranOutUncertaintyLitres,
        afterFill: false,
      );
    }
    final bars = refuel.gaugeBars;
    if (bars == null) return null;
    final levels = bike.gaugeLevels;
    if (levels != null) {
      return _fromMakerLevels(bars, refuel.justDropped, levels, bike);
    }
    if (refuel.justDropped) {
      return TankReading(
        litres: bars == 0 ? bar / 2 : bars * bar,
        uncertaintyLitres: bike.prefillUncertaintyLitres,
        afterFill: false,
      );
    }
    return bars == 0
        ? TankReading(
            litres: bar / 4,
            uncertaintyLitres: bar / 4,
            afterFill: false,
          )
        : TankReading(
            litres: (bars - 0.5) * bar,
            uncertaintyLitres: bar / 2,
            afterFill: false,
          );
  }

  /// A bars reading on a gauge whose drop points the maker gives. drop(N)
  /// is the litres when the gauge drops to N bars; drop(all bars) is the
  /// tank. N bars show while the fuel is above drop(N − 1) and at most
  /// drop(N) (above 0 for N = 0).
  ///
  /// | Reading               | Litres                      | U                   |
  /// |-----------------------|-----------------------------|---------------------|
  /// | just dropped to N     | drop(N)                     | prefill U (0.5 L)   |
  /// | N, any other time     | middle of drop(N − 1)…drop(N) | half that span    |
  static TankReading _fromMakerLevels(
    int bars,
    bool justDropped,
    List<double> levels,
    Bike bike,
  ) {
    // A reading above the gauge's count is warned about; read it as full.
    final n = bars > levels.length ? levels.length : bars;
    double drop(int n) => n >= levels.length ? bike.tankLitres : levels[n];
    if (justDropped) {
      return TankReading(
        litres: drop(n),
        uncertaintyLitres: bike.prefillUncertaintyLitres,
        afterFill: false,
      );
    }
    final low = n == 0 ? 0.0 : drop(n - 1);
    final high = drop(n);
    return TankReading(
      litres: (low + high) / 2,
      uncertaintyLitres: (high - low) / 2,
      afterFill: false,
    );
  }

  /// Litres in the tank at the reading's moment.
  final double litres;

  /// ± litres.
  final double uncertaintyLitres;

  /// FULL is known after filling, so its own fill comes before the moment;
  /// every other reading is taken before filling.
  final bool afterFill;
}

/// The U of a reading at the rider's usual moment: what the next anchor is
/// assumed to be when projecting an open measurement's accuracy.
double usualReadingUncertainty(AnchorLevel usual, Bike bike) =>
    usual.kind == AnchorKind.full
    ? bike.fullUncertaintyLitres
    : bike.prefillUncertaintyLitres;
