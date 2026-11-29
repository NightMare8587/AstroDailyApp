import 'kundli.dart';
import 'models.dart';

/// One of the day's five planet cards: a life area, the planet that stands for it, where that planet sits in the
/// person's chart, and the day's lines about it.
class PlanetCard {
  const PlanetCard({
    required this.area,
    required this.areaName,
    required this.planet,
    required this.planetName,
    required this.sign,
    required this.house,
    required this.score,
    required this.headline,
    required this.message,
    this.inSign,
    this.inHouse,
    this.locked = false,
  });
  final String area; // career | money | relationships | health | mind
  final Named areaName;
  final String planet; // Sun ... Ketu
  final Named planetName;
  final SignRef sign;
  final int house;
  final int score; // the day's score for the area, out of 5
  final String headline;
  final String message;
  final Named? inSign; // from the content library, draft until reviewed
  final Named? inHouse;
  final bool locked; // a free account sees which planet it is, but not the day's words (Premium)

  factory PlanetCard.fromJson(Map<String, dynamic> j) {
    final m = j['meaning'];
    Named? named(String k) => m is Map<String, dynamic> && m[k] is Map<String, dynamic> ? Named.fromJson(m[k] as Map<String, dynamic>) : null;
    return PlanetCard(
      area: j['area'] as String,
      areaName: Named.fromJson(j['area_name'] as Map<String, dynamic>),
      planet: j['planet'] as String,
      planetName: Named.fromJson(j['planet_name'] as Map<String, dynamic>),
      sign: SignRef.fromJson(j['sign'] as Map<String, dynamic>),
      house: j['house'] as int,
      score: j['score'] as int,
      headline: j['headline'] as String,
      message: j['message'] as String,
      inSign: named('in_sign'),
      inHouse: named('in_house'),
      locked: j['locked'] as bool? ?? false,
    );
  }
}
