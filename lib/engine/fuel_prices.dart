import 'dart:convert';

/// One city's petrol price from `assets/fuel_prices.json` (v4.1.4): a
/// starting price for riders who haven't entered their own yet.
class CityPrice {
  const CityPrice(this.city, this.petrol);

  final String city;

  /// Regular petrol, ₹ per litre.
  final double petrol;
}

/// The city price list and the day it was read.
class CityPrices {
  const CityPrices({required this.asOf, required this.cities});

  /// No list (tests, or a build without the file).
  static final none = CityPrices(asOf: DateTime(2000), cities: const []);

  final DateTime asOf;

  /// Sorted by name.
  final List<CityPrice> cities;

  CityPrice? of(String? city) {
    for (final c in cities) {
      if (c.city == city) return c;
    }
    return null;
  }
}

/// Parses the list. Throws [FormatException] if malformed.
CityPrices parseCityPrices(String jsonText) {
  final root = jsonDecode(jsonText);
  if (root is! Map<String, Object?>) {
    throw const FormatException('fuel_prices.json: expected an object');
  }
  final asOf = DateTime.tryParse('${root['asOf']}');
  final list = root['cities'];
  if (asOf == null || list is! List<Object?>) {
    throw const FormatException('fuel_prices.json: asOf and cities needed');
  }
  final cities = <CityPrice>[];
  for (final item in list) {
    if (item is! Map<String, Object?>) {
      throw const FormatException('fuel_prices.json: a city must be an object');
    }
    final city = item['city'];
    final petrol = item['petrol'];
    if (city is! String ||
        city.isEmpty ||
        petrol is! num ||
        petrol <= 50 ||
        petrol >= 200) {
      throw FormatException('fuel_prices.json: bad entry $item');
    }
    cities.add(CityPrice(city, petrol.toDouble()));
  }
  cities.sort((a, b) => a.city.compareTo(b.city));
  return CityPrices(asOf: asOf, cities: cities);
}
