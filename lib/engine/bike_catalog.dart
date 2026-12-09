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

  /// The maker's name: "Hero", "Honda", "Bajaj", "TVS".
  String get maker => model.split(' ').first;

  /// A [Bike] of this model, with the overrides from Bike setup.
  Bike toBike({
    double? tankLitres,
    int? gaugeBars,
    double? prefillUncertaintyLitres,
    int? odometerDigits,
  }) => Bike(
    model: model,
    tankLitres: tankLitres ?? this.tankLitres,
    gaugeBars: gaugeBars ?? this.gaugeBars,
    expectedKmplMin: expectedKmplMin,
    expectedKmplMax: expectedKmplMax,
    prefillUncertaintyLitres:
        prefillUncertaintyLitres ?? Bike.defaultPrefillUncertaintyLitres,
    odometerDigits: odometerDigits ?? Bike.defaultOdometerDigits,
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
