/// Engine inputs: the bike, and the ordered log of refuels and services.
///
/// Pure Dart. Nothing under lib/engine/ may import Flutter or do I/O.
library;

/// The bike being tracked, with the values the engine needs.
class Bike {
  Bike({
    required this.model,
    required this.tankLitres,
    required this.gaugeBars,
    required this.expectedKmplMin,
    required this.expectedKmplMax,
    this.prefillUncertaintyLitres = defaultPrefillUncertaintyLitres,
    this.fullUncertaintyLitres = defaultFullUncertaintyLitres,
    this.ranOutUncertaintyLitres = defaultRanOutUncertaintyLitres,
    this.odometerDigits = defaultOdometerDigits,
    this.gaugeLevels,
  }) {
    _require(
      odometerDigits >= 4 && odometerDigits <= 7,
      'odometerDigits must be 4 to 7',
    );
    _require(tankLitres.isFinite && tankLitres > 0, 'tankLitres must be > 0');
    _require(gaugeBars > 0, 'gaugeBars must be > 0');
    _require(
      expectedKmplMin.isFinite &&
          expectedKmplMax.isFinite &&
          expectedKmplMin > 0 &&
          expectedKmplMin < expectedKmplMax,
      'expected range must satisfy 0 < expectedKmplMin < expectedKmplMax',
    );
    _require(
      prefillUncertaintyLitres.isFinite && prefillUncertaintyLitres >= 0,
      'prefillUncertaintyLitres must be >= 0',
    );
    _require(
      fullUncertaintyLitres.isFinite && fullUncertaintyLitres >= 0,
      'fullUncertaintyLitres must be >= 0',
    );
    _require(
      ranOutUncertaintyLitres.isFinite && ranOutUncertaintyLitres >= 0,
      'ranOutUncertaintyLitres must be >= 0',
    );
    final levels = gaugeLevels;
    if (levels != null) {
      _require(
        levels.length == gaugeBars,
        'gaugeLevels needs one level per bar',
      );
      for (var n = 0; n < levels.length; n++) {
        final level = levels[n];
        _require(
          level.isFinite &&
              level > (n == 0 ? 0 : levels[n - 1]) &&
              level < tankLitres,
          'gaugeLevels must rise from above 0 to below the tank',
        );
      }
    }
  }

  /// Default U for a reading taken just as a bar dropped, in litres.
  static const double defaultPrefillUncertaintyLitres = 0.5;

  /// Default U per FULL (filled to the neck) reading, in litres.
  static const double defaultFullUncertaintyLitres = 0.15;

  /// Default U when the tank ran dry: only the fuel the pump can't reach is
  /// left (owner, Dec 2026).
  static const double defaultRanOutUncertaintyLitres = 0.2;

  /// Until the owner checks the bike: a 5-digit odometer rolls over at 99,999.
  static const int defaultOdometerDigits = 5;

  final String model;

  /// Tank capacity in litres.
  final double tankLitres;

  /// Number of bars the fuel gauge shows when full.
  final int gaugeBars;

  /// Litres one bar stands for, when bars are taken as evenly spaced. Real
  /// gauges are often not (see CLAUDE.md); [gaugeLevels] says where they
  /// really drop, when the maker's manual tells.
  double get barLitres => tankLitres / gaugeBars;

  /// From the maker's manual: the litres in the tank at the moment the gauge
  /// drops to N bars, for N = 0 … [gaugeBars] − 1 (rising). Null when not
  /// known: bars are then taken as evenly spaced. Not stored with the bike;
  /// the app attaches it from the catalog ([withCatalogModel]).
  final List<double>? gaugeLevels;

  /// This bike with [min]…[max] as its expected km/L range.
  Bike withExpectedKmpl(double min, double max) => Bike(
    model: model,
    tankLitres: tankLitres,
    gaugeBars: gaugeBars,
    expectedKmplMin: min,
    expectedKmplMax: max,
    prefillUncertaintyLitres: prefillUncertaintyLitres,
    fullUncertaintyLitres: fullUncertaintyLitres,
    ranOutUncertaintyLitres: ranOutUncertaintyLitres,
    odometerDigits: odometerDigits,
    gaugeLevels: gaugeLevels,
  );

  /// This bike with [levels] as its [gaugeLevels].
  Bike withGaugeLevels(List<double>? levels) => Bike(
    model: model,
    tankLitres: tankLitres,
    gaugeBars: gaugeBars,
    expectedKmplMin: expectedKmplMin,
    expectedKmplMax: expectedKmplMax,
    prefillUncertaintyLitres: prefillUncertaintyLitres,
    fullUncertaintyLitres: fullUncertaintyLitres,
    ranOutUncertaintyLitres: ranOutUncertaintyLitres,
    odometerDigits: odometerDigits,
    gaugeLevels: levels,
  );

  /// Plausibility fence: a closed chain outside this km/L range is flagged.
  final double expectedKmplMin;
  final double expectedKmplMax;

  /// U for a reading taken just as a bar dropped (the rider's usual
  /// moment): ± litres. Other bar readings use half the bar's span (see
  /// [TankReading]).
  final double prefillUncertaintyLitres;

  /// U for one FULL reading, ± litres.
  final double fullUncertaintyLitres;

  /// U for a "ran out of fuel" reading, ± litres.
  final double ranOutUncertaintyLitres;

  /// Digits on the odometer. A drop of more than 90% of the maximum reading
  /// is a rollover, not an error.
  final int odometerDigits;

  /// The reading after the maximum: 100000 for 5 digits.
  int get odometerModulus {
    var modulus = 1;
    for (var i = 0; i < odometerDigits; i++) {
      modulus *= 10;
    }
    return modulus;
  }

  /// The highest reading the odometer can show: 99999 for 5 digits.
  int get odometerMax => odometerModulus - 1;
}

/// One item in the bike's log. The engine reads the log in list order.
sealed class LogEntry {
  LogEntry({required this.id, required this.date});

  /// Stable unique id, assigned by storage.
  final String id;

  /// When it happened. Only checked for ordering mistakes: list order is
  /// what the engine follows.
  final DateTime date;

  /// Odometer reading in km, if known.
  int? get odometer;
}

/// A refuel. Only [amount], [pricePerLitre] and [date] are needed; one
/// with an [odometer] AND a gauge reading is an anchor ([isAnchor]).
final class RefuelEntry extends LogEntry {
  RefuelEntry({
    required super.id,
    required super.date,
    this.odometer,
    required this.amount,
    required this.pricePerLitre,
    this.gaugeBars,
    this.isFull = false,
    this.ranOut = false,
    this.justDropped = false,
    this.pumpLitres,
    this.grade,
    this.note = '',
  }) {
    final odo = odometer;
    final bars = gaugeBars;
    _require(amount.isFinite && amount >= 0, 'amount (₹) must be >= 0');
    _require(
      pricePerLitre.isFinite && pricePerLitre > 0,
      'pricePerLitre (₹/L) must be > 0',
    );
    _require(odo == null || odo >= 0, 'odometer (km) must be >= 0');
    _require(bars == null || bars >= 0, 'gaugeBars must be >= 0');
    _require(
      [isFull, ranOut, bars != null].where((set) => set).length <= 1,
      'the gauge is bars (read before filling), Full or Ran out: one at most',
    );
    _require(
      !justDropped || bars != null,
      '"just dropped" goes with a bars reading',
    );
    final pump = pumpLitres;
    _require(
      pump == null || (pump.isFinite && pump > 0),
      'pumpLitres must be > 0',
    );
  }

  @override
  final int? odometer;

  /// Money paid, in ₹.
  final double amount;

  /// Price in ₹ per litre.
  final double pricePerLitre;

  /// Gauge bars read BEFORE filling. Null when unknown, or when [isFull] or
  /// [ranOut].
  final int? gaugeBars;

  /// The tank was filled to the neck.
  final bool isFull;

  /// The bike ran out of fuel before this refuel.
  final bool ranOut;

  /// The bars reading was taken just as a bar went off (the rider's usual
  /// moment), so the level is known more closely.
  final bool justDropped;

  /// Bars, Full or Ran out was recorded.
  bool get hasGaugeReading => gaugeBars != null || isFull || ranOut;

  /// An odometer and a gauge reading: this refuel can start and end chains.
  bool get isAnchor => odometer != null && hasGaugeReading;

  /// What kind of petrol it was, if recorded. Only used for comparisons.
  final FuelGrade? grade;

  /// Free text for the owner. The engine ignores it.
  final String note;

  /// The litres the pump showed, when the rider typed them (idea E). Exact,
  /// so they replace amount ÷ price.
  final double? pumpLitres;

  /// Litres added: the pump's figure, else amount ÷ price per litre.
  double get litres => pumpLitres ?? amount / pricePerLitre;

  /// A reading without a fill (v4.1.4, "Update odometer"): ₹0, the
  /// odometer, and maybe the gauge. With both readings it is an anchor that
  /// adds no fuel: the measuring rule is unchanged, since fuel burned =
  /// litres added (0 here) + start level − end level. Not a refuel for
  /// counts, spend or prices.
  bool get isReading => amount == 0 && pumpLitres == null;
}

/// The fills in a log: refuels that put petrol in, without the plain
/// readings ([RefuelEntry.isReading]).
extension Fills on Iterable<LogEntry> {
  Iterable<RefuelEntry> get fills =>
      whereType<RefuelEntry>().where((r) => !r.isReading);
}

/// The kind of petrol in a refuel. Recording it lets the owner compare
/// mileage by fuel with evidence instead of anecdotes.
enum FuelGrade {
  /// Regular petrol (E20 at most Indian pumps since 2025).
  regular,

  /// Premium / high-octane (XP95, Power, Speed, V-Power, ...).
  premium,

  /// Ethanol-free or E10, where a pump sells it.
  lowEthanol,
}

/// A service visit. It ends any open chain without a result and starts a new
/// estimate period: results from before and after it are never averaged.
final class ServiceEvent extends LogEntry {
  ServiceEvent({
    required super.id,
    required super.date,
    required this.odometer,
    this.note = '',
  }) {
    _require(odometer >= 0, 'odometer (km) must be >= 0');
  }

  @override
  final int odometer;

  final String note;
}

/// The user's answer for a closed chain.
enum ChainDecisionKind {
  /// "Bike may need attention": count it even though it is out of range.
  accept,

  /// "Discard chain": never count it.
  discard,
}

/// A decision about the chain between two anchors. Keyed by both anchors, so
/// it stops applying if the chain's boundaries change.
class ChainDecision {
  const ChainDecision({
    required this.startEntryId,
    required this.endEntryId,
    required this.kind,
  });

  final String startEntryId;
  final String endEntryId;
  final ChainDecisionKind kind;
}

void _require(bool condition, String message) {
  if (!condition) throw ArgumentError(message);
}
