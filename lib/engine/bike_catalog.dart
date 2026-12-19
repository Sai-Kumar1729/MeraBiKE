/// The bundled bike catalog (assets/bikes.json): model specs and expected
/// km/L ranges. Parsing only; the caller loads the text.
library;

import 'dart:convert';

import 'care.dart';
import 'models.dart';

class BikeModel {
  const BikeModel({
    required this.model,
    required this.tankLitres,
    required this.gaugeBars,
    required this.expectedKmplMin,
    required this.expectedKmplMax,
    required this.verified,
    this.care = const {},
    this.careFromManual = false,
    this.careSource,
    this.gaugeLevels,
    this.look = BikeLook.plain,
  });

  factory BikeModel.fromJson(Map<String, Object?> json) => BikeModel(
    model: _field<String>(json, 'model'),
    tankLitres: _field<num>(json, 'tankLitres').toDouble(),
    gaugeBars: _field<int>(json, 'gaugeBars'),
    expectedKmplMin: _field<num>(json, 'expectedKmplMin').toDouble(),
    expectedKmplMax: _field<num>(json, 'expectedKmplMax').toDouble(),
    verified: _field<bool>(json, 'verified'),
    care: _care(json['care']),
    careFromManual: json['careFromManual'] == true,
    careSource: json['careSource'] as String?,
    gaugeLevels: _levels(json),
    look: BikeLook.fromJson(json['look'], json['model']),
  );

  final String model;
  final double tankLitres;
  final int gaugeBars;
  final double expectedKmplMin;
  final double expectedKmplMax;

  /// False until the owner has checked these numbers.
  final bool verified;

  /// The maker's maintenance schedule for the care items it covers.
  final Map<CareItem, CareInterval> care;

  /// True only when [care] was read from the maker's own document.
  final bool careFromManual;

  /// Where [care] came from, for the owner (not shown to riders).
  final String? careSource;

  /// From the maker's manual: litres when the gauge drops to 0, 1, …
  /// bars (see [Bike.gaugeLevels]). Null when the manual doesn't say.
  final List<double>? gaugeLevels;

  /// How the app draws this model (its own simple side view).
  final BikeLook look;

  /// Whether a bike set up with [tankLitres] and [gaugeBars] still matches
  /// this model's gauge, so its [gaugeLevels] apply.
  bool gaugeMatches(double tankLitres, int gaugeBars) =>
      tankLitres == this.tankLitres && gaugeBars == this.gaugeBars;

  /// The maker's name: "Hero", "Honda", "Bajaj", "TVS".
  String get maker => model.split(' ').first;

  /// A [Bike] of this model, with the overrides from Bike setup.
  Bike toBike({
    double? tankLitres,
    int? gaugeBars,
    double? prefillUncertaintyLitres,
    int? odometerDigits,
  }) {
    final tank = tankLitres ?? this.tankLitres;
    final bars = gaugeBars ?? this.gaugeBars;
    return Bike(
      model: model,
      tankLitres: tank,
      gaugeBars: bars,
      expectedKmplMin: expectedKmplMin,
      expectedKmplMax: expectedKmplMax,
      prefillUncertaintyLitres:
          prefillUncertaintyLitres ?? Bike.defaultPrefillUncertaintyLitres,
      odometerDigits: odometerDigits ?? Bike.defaultOdometerDigits,
      gaugeLevels: gaugeMatches(tank, bars) ? gaugeLevels : null,
    );
  }
}

/// [bike] with what the catalog knows of its model today: the expected km/L
/// range (so a corrected range reaches riders who set up earlier), and the
/// maker's gauge levels while the rider keeps the maker's tank size and bar
/// count (otherwise bars count as evenly spaced). An unlisted bike keeps its
/// own range.
Bike withCatalogModel(Bike bike, Iterable<BikeModel> catalog) {
  for (final model in catalog) {
    if (model.model == bike.model) {
      return bike
          .withExpectedKmpl(model.expectedKmplMin, model.expectedKmplMax)
          .withGaugeLevels(
            model.gaugeMatches(bike.tankLitres, bike.gaugeBars)
                ? model.gaugeLevels
                : null,
          );
    }
  }
  return bike.withGaugeLevels(null);
}

/// The headlamp of a [BikeLook].
enum LampStyle { visor, round, cowl, sharp, fairing }

enum TankStyle { slim, shrouded, muscular }

enum SeatStyle { single, stepped, split }

enum TailStyle { classic, raised }

enum WheelStyle { alloy, spoke }

enum ExhaustStyle { long, short, underbelly }

enum ShockStyle { twin, mono }

/// How the app draws a bike model: our own simple side view, built from a
/// few traits (no logos or badges). The defaults are a plain commuter.
class BikeLook {
  const BikeLook({
    this.headlamp = LampStyle.visor,
    this.tank = TankStyle.slim,
    this.seat = SeatStyle.single,
    this.tail = TailStyle.classic,
    this.wheels = WheelStyle.alloy,
    this.frontDisc = false,
    this.exhaust = ExhaustStyle.long,
    this.shock = ShockStyle.twin,
    this.guard = false,
    this.drl = false,
    this.chrome = false,
    this.rack = false,
    this.paint = defaultPaint,
  });

  /// A deep red: the commuter colour seen most on Indian roads.
  static const defaultPaint = 0xFFB3261E;

  /// `{"headlamp": "cowl", "frontDisc": true}`: only what differs from a
  /// plain commuter. Unknown traits or values are errors, so a typo in
  /// bikes.json fails the tests.
  factory BikeLook.fromJson(Object? json, Object? model) {
    if (json == null) return plain;
    if (json is! Map<String, Object?>) {
      throw FormatException('bikes.json: "look" of $model must be an object');
    }
    T pick<T extends Enum>(String key, List<T> values, T fallback) {
      final raw = json[key];
      if (raw == null) return fallback;
      for (final value in values) {
        if (value.name == raw) return value;
      }
      throw FormatException('bikes.json: look "$key" of $model: $raw');
    }

    bool flag(String key) {
      final raw = json[key] ?? false;
      if (raw is! bool) {
        throw FormatException('bikes.json: look "$key" of $model: $raw');
      }
      return raw;
    }

    const known = {
      'headlamp', 'tank', 'seat', 'tail', 'wheels', 'frontDisc', //
      'exhaust', 'shock', 'guard', 'drl', 'chrome', 'rack', 'paint',
    };
    for (final key in json.keys) {
      if (!known.contains(key)) {
        throw FormatException('bikes.json: unknown look "$key" of $model');
      }
    }
    return BikeLook(
      headlamp: pick('headlamp', LampStyle.values, LampStyle.visor),
      tank: pick('tank', TankStyle.values, TankStyle.slim),
      seat: pick('seat', SeatStyle.values, SeatStyle.single),
      tail: pick('tail', TailStyle.values, TailStyle.classic),
      wheels: pick('wheels', WheelStyle.values, WheelStyle.alloy),
      frontDisc: flag('frontDisc'),
      exhaust: pick('exhaust', ExhaustStyle.values, ExhaustStyle.long),
      shock: pick('shock', ShockStyle.values, ShockStyle.twin),
      guard: flag('guard'),
      drl: flag('drl'),
      chrome: flag('chrome'),
      rack: flag('rack'),
      paint: switch (json['paint']) {
        null => defaultPaint,
        final Object raw =>
          parsePaint(raw) ??
              (throw FormatException(
                'bikes.json: look "paint" of $model: $raw',
              )),
      },
    );
  }

  /// `#RRGGBB` as an opaque ARGB colour, or null when it isn't one.
  static int? parsePaint(Object? raw) {
    if (raw is! String || !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(raw)) {
      return null;
    }
    return 0xFF000000 | int.parse(raw.substring(1), radix: 16);
  }

  /// [paint] as `#RRGGBB`.
  static String paintHex(int paint) =>
      '#${(paint & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// A plain commuter: for unlisted bikes and the welcome screen.
  static const plain = BikeLook();

  final LampStyle headlamp;
  final TankStyle tank;
  final SeatStyle seat;
  final TailStyle tail;
  final WheelStyle wheels;
  final bool frontDisc;
  final ExhaustStyle exhaust;
  final ShockStyle shock;

  /// A crash guard in front of the engine.
  final bool guard;

  /// A daytime running light by the headlamp.
  final bool drl;

  /// A chrome guard on the silencer.
  final bool chrome;

  /// A luggage carrier behind the seat.
  final bool rack;

  /// The body colour, ARGB: a colour the model is commonly sold in.
  final int paint;

  @override
  bool operator ==(Object other) =>
      other is BikeLook &&
      other.headlamp == headlamp &&
      other.tank == tank &&
      other.seat == seat &&
      other.tail == tail &&
      other.wheels == wheels &&
      other.frontDisc == frontDisc &&
      other.exhaust == exhaust &&
      other.shock == shock &&
      other.guard == guard &&
      other.drl == drl &&
      other.chrome == chrome &&
      other.rack == rack &&
      other.paint == paint;

  @override
  int get hashCode => Object.hash(
    headlamp,
    tank,
    seat,
    tail,
    wheels,
    frontDisc,
    exhaust,
    shock,
    guard,
    drl,
    chrome,
    rack,
    paint,
  );
}

/// Parses `{"models": [{...}, ...]}`. Throws [FormatException] if malformed.
List<BikeModel> parseBikeCatalog(String jsonText) {
  final root = jsonDecode(jsonText);
  if (root is! Map<String, Object?>) {
    throw const FormatException('bikes.json: expected a JSON object');
  }
  final models = root['models'];
  if (models is! List<Object?>) {
    throw const FormatException('bikes.json: "models" must be a list');
  }
  return [
    for (final model in models)
      if (model is Map<String, Object?>)
        BikeModel.fromJson(model)
      else
        throw const FormatException('bikes.json: each model must be an object'),
  ];
}

/// `{"engineOil": {"km": 6000, "days": 180}, ...}`; unknown items are
/// skipped, and a missing schedule is empty.
Map<CareItem, CareInterval> _care(Object? json) {
  if (json == null) return const {};
  if (json is! Map<String, Object?>) {
    throw const FormatException('bikes.json: "care" must be an object');
  }
  final items = CareItem.values.asNameMap();
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (items[key] case final item? when value is Map<String, Object?>)
        item: CareInterval(
          everyKm: (value['km'] as num?)?.toInt(),
          everyDays: (value['days'] as num?)?.toInt(),
        ),
  };
}

T _field<T>(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! T) {
    throw FormatException('bikes.json: "$key" must be a $T, got $value');
  }
  return value;
}

/// `"gaugeLevels": [1.9, 3, 4, 5, 8]`: one rising level per bar, each
/// above 0 and below the tank. Null when absent.
List<double>? _levels(Map<String, Object?> json) {
  final raw = json['gaugeLevels'];
  if (raw == null) return null;
  final bars = json['gaugeBars'];
  final tank = json['tankLitres'];
  if (raw is! List<Object?> ||
      raw.any((v) => v is! num) ||
      raw.length != bars ||
      tank is! num) {
    throw FormatException(
      'bikes.json: "gaugeLevels" of ${json['model']} must be one number '
      'per bar',
    );
  }
  final levels = [for (final v in raw) (v! as num).toDouble()];
  for (var n = 0; n < levels.length; n++) {
    if (levels[n] <= (n == 0 ? 0 : levels[n - 1]) || levels[n] >= tank) {
      throw FormatException(
        'bikes.json: "gaugeLevels" of ${json['model']} must rise from above '
        '0 to below the tank',
      );
    }
  }
  return levels;
}
