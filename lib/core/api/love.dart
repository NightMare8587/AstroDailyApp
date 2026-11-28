import 'kundli.dart';
import 'models.dart';

/// A planet and where it sits (the sign and house).
class PlacedPlanet {
  const PlacedPlanet({required this.key, required this.name, required this.sign, required this.house});
  final String key; // Sun ... Ketu
  final Named name;
  final SignRef sign;
  final int house;

  factory PlacedPlanet.fromJson(Map<String, dynamic> j) => PlacedPlanet(
        key: j['key'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        sign: SignRef.fromJson(j['sign'] as Map<String, dynamic>),
        house: j['house'] as int,
      );
}

/// A planet without a place (the ones in the 7th house).
class PlanetRef {
  const PlanetRef(this.key, this.name);
  final String key;
  final Named name;
}

/// The chart facts behind the love reading, for the page to show as icons.
class LoveFacts {
  const LoveFacts({required this.lagna, required this.seventhSign, required this.inSeventh, required this.venus, required this.navamsaLagna});
  final SignRef lagna;
  final SignRef seventhSign;
  final List<PlanetRef> inSeventh;
  final PlacedPlanet venus;
  final SignRef navamsaLagna;

  factory LoveFacts.fromJson(Map<String, dynamic> j) => LoveFacts(
        lagna: SignRef.fromJson(j['lagna'] as Map<String, dynamic>),
        seventhSign: SignRef.fromJson(j['seventh_sign'] as Map<String, dynamic>),
        inSeventh: [for (final p in j['in_seventh'] as List) PlanetRef((p as Map<String, dynamic>)['key'] as String, Named.fromJson(p['name'] as Map<String, dynamic>))],
        venus: PlacedPlanet.fromJson(j['venus'] as Map<String, dynamic>),
        navamsaLagna: SignRef.fromJson(j['navamsa_lagna'] as Map<String, dynamic>),
      );
}

class LoveReading {
  const LoveReading({required this.text, required this.facts});
  final String text;
  final LoveFacts facts;
}
