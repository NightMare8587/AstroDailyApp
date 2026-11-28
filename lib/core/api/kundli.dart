import 'models.dart';

/// A sign or a nakshatra: its number and its names.
class SignRef {
  const SignRef(this.number, this.name);
  final int number; // sign 1..12, or nakshatra 1..27
  final Named name;

  factory SignRef.fromJson(Map<String, dynamic> j) => SignRef(j['number'] as int, Named(j['en'] as String, (j['hi'] ?? '') as String));
}

/// What a body stands for and what its sign and house add (from the server; draft until a reviewer approves it).
class Meaning {
  const Meaning({required this.about, required this.inSign, this.inHouse, required this.status});
  final Named about;
  final Named inSign;
  final Named? inHouse; // not for the Lagna
  final String status; // draft | reviewed

  static Meaning? fromJson(Object? j) {
    if (j is! Map<String, dynamic>) return null;
    final house = j['in_house'];
    return Meaning(
      about: Named.fromJson(j['about'] as Map<String, dynamic>),
      inSign: Named.fromJson(j['in_sign'] as Map<String, dynamic>),
      inHouse: house is Map<String, dynamic> ? Named.fromJson(house) : null,
      status: (j['status'] as String?) ?? 'draft',
    );
  }
}

/// A simple guide to how strongly a planet sits (sign and house): strong, steady or tender.
class KStrength {
  const KStrength({required this.score, required this.level, required this.name});
  final int score;
  final String level; // strong | steady | tender
  final Named name;

  factory KStrength.fromJson(Map<String, dynamic> j) => KStrength(score: j['score'] as int, level: j['level'] as String, name: Named.fromJson(j['name'] as Map<String, dynamic>));
}

/// The houses a planet looks at and the planets standing in them.
class KAspects {
  const KAspects({required this.houses, required this.planets});
  final List<int> houses;
  final List<String> planets; // planet keys

  factory KAspects.fromJson(Map<String, dynamic> j) => KAspects(houses: [for (final h in j['houses'] as List) h as int], planets: [for (final p in j['planets'] as List) p as String]);
}

/// A yoga, dosha or phase (Sade Sati) that is present in the chart.
class KYoga {
  const KYoga({required this.key, required this.kind, required this.name, required this.text, required this.planets});
  final String key; // mangal_dosha, gajakesari, sade_sati ...
  final String kind; // yoga | dosha | phase
  final Named name;
  final Named text;
  final List<String> planets;

  factory KYoga.fromJson(Map<String, dynamic> j) => KYoga(
        key: j['key'] as String,
        kind: j['kind'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        text: Named.fromJson(j['text'] as Map<String, dynamic>),
        planets: [for (final p in j['planets'] as List) p as String],
      );
}

class KPlanet {
  const KPlanet({required this.key, required this.name, required this.sign, required this.degree, required this.nakshatra, required this.pada, required this.house, required this.retrograde, required this.navamsaSign, required this.saptamsaSign, required this.dashamsaSign, required this.strength, required this.aspects, this.dignity, this.meaning});
  final String key; // Sun, Moon, Mars, Mercury, Jupiter, Venus, Saturn, Rahu, Ketu
  final Named name;
  final SignRef sign;
  final double degree; // within the sign
  final SignRef nakshatra;
  final int pada;
  final int house;
  final bool retrograde;
  final int navamsaSign; // the sign it is in in the Navamsa (D9) chart, 1..12
  final int saptamsaSign; // ... in the D7 chart (children)
  final int dashamsaSign; // ... in the D10 chart (career)
  final String? dignity; // own | exalted | debilitated | null
  final KStrength strength;
  final KAspects aspects;
  final Meaning? meaning;

  factory KPlanet.fromJson(Map<String, dynamic> j) => KPlanet(
        key: j['key'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        sign: SignRef.fromJson(j['sign'] as Map<String, dynamic>),
        degree: (j['degree_in_sign'] as num).toDouble(),
        nakshatra: SignRef.fromJson(j['nakshatra'] as Map<String, dynamic>),
        pada: j['pada'] as int,
        house: j['house'] as int,
        retrograde: j['retrograde'] as bool,
        navamsaSign: SignRef.fromJson(j['navamsa_sign'] as Map<String, dynamic>).number,
        saptamsaSign: SignRef.fromJson(j['saptamsa_sign'] as Map<String, dynamic>).number,
        dashamsaSign: SignRef.fromJson(j['dashamsa_sign'] as Map<String, dynamic>).number,
        dignity: j['dignity'] as String?,
        strength: KStrength.fromJson(j['strength'] as Map<String, dynamic>),
        aspects: KAspects.fromJson(j['aspects'] as Map<String, dynamic>),
        meaning: Meaning.fromJson(j['meaning']),
      );
}

class KLagna {
  const KLagna({required this.sign, required this.degree, required this.nakshatra, required this.pada, required this.navamsaSign, required this.saptamsaSign, required this.dashamsaSign, this.meaning});
  final SignRef sign;
  final int navamsaSign; // the Lagna's sign in the Navamsa (D9) chart
  final int saptamsaSign; // ... D7
  final int dashamsaSign; // ... D10
  final double degree;
  final SignRef nakshatra;
  final int pada;
  final Meaning? meaning;

  factory KLagna.fromJson(Map<String, dynamic> j) => KLagna(
        sign: SignRef.fromJson(j['sign'] as Map<String, dynamic>),
        degree: (j['degree_in_sign'] as num).toDouble(),
        nakshatra: SignRef.fromJson(j['nakshatra'] as Map<String, dynamic>),
        pada: j['pada'] as int,
        navamsaSign: SignRef.fromJson(j['navamsa_sign'] as Map<String, dynamic>).number,
        saptamsaSign: SignRef.fromJson(j['saptamsa_sign'] as Map<String, dynamic>).number,
        dashamsaSign: SignRef.fromJson(j['dashamsa_sign'] as Map<String, dynamic>).number,
        meaning: Meaning.fromJson(j['meaning']),
      );
}

/// One period (main, sub or sub-sub) of the Vimshottari system.
class KPeriod {
  const KPeriod({required this.lord, required this.start, required this.end, this.meaning, this.subs = const []});
  final Named lord;

  /// The first and last day of the period, as dates in the birth place's own time zone (so the day shown is the day
  /// the server means, whatever zone the phone is in). Held as UTC midnights; only year, month and day matter.
  final DateTime start;
  final DateTime end;
  final Named? meaning; // what the period is like (from the server, draft until reviewed)
  final List<KPeriod> subs; // a main period's nine sub-periods

  static DateTime _day(String iso) => DateTime.utc(int.parse(iso.substring(0, 4)), int.parse(iso.substring(5, 7)), int.parse(iso.substring(8, 10)));

  factory KPeriod.fromJson(Map<String, dynamic> j) {
    final m = j['meaning'];
    final subs = j['antardashas'];
    return KPeriod(
      lord: Named.fromJson(j['lord'] as Map<String, dynamic>),
      start: _day(j['start'] as String),
      end: _day(j['end'] as String),
      meaning: m is Map<String, dynamic> ? Named.fromJson(m) : null,
      subs: subs is List ? [for (final s in subs) KPeriod.fromJson(s as Map<String, dynamic>)] : const [],
    );
  }
}

class KDasha {
  const KDasha({required this.mahadashas, this.mahadasha, this.antardasha, this.pratyantardasha});
  final List<KPeriod> mahadashas; // all nine main periods in order
  final KPeriod? mahadasha; // the running ones, null when the date is outside the 120 years
  final KPeriod? antardasha;
  final KPeriod? pratyantardasha;

  factory KDasha.fromJson(Map<String, dynamic> j) {
    final cur = j['current'] as Map<String, dynamic>?;
    KPeriod? period(String k) => cur == null ? null : KPeriod.fromJson(cur[k] as Map<String, dynamic>);
    return KDasha(
      mahadashas: (j['mahadashas'] as List).map((e) => KPeriod.fromJson(e as Map<String, dynamic>)).toList(),
      mahadasha: period('mahadasha'),
      antardasha: period('antardasha'),
      pratyantardasha: period('pratyantardasha'),
    );
  }
}

/// A birth chart (kundli): lagna, the nine grahas, and the running periods.
class Kundli {
  const Kundli({required this.lagna, required this.planets, required this.dasha, this.yogas = const []});
  final KLagna lagna;
  final List<KPlanet> planets;
  final KDasha dasha;
  final List<KYoga> yogas; // the yogas, doshas and phases that are present

  KPlanet planet(String key) => planets.firstWhere((p) => p.key == key);

  factory Kundli.fromJson(Map<String, dynamic> j) => Kundli(
        lagna: KLagna.fromJson(j['lagna'] as Map<String, dynamic>),
        planets: (j['planets'] as List).map((e) => KPlanet.fromJson(e as Map<String, dynamic>)).toList(),
        dasha: KDasha.fromJson(j['dasha'] as Map<String, dynamic>),
        yogas: [for (final y in (j['yogas'] as List? ?? const [])) KYoga.fromJson(y as Map<String, dynamic>)],
      );
}

/// The element of a sign: 0 fire, 1 earth, 2 air, 3 water (Aries, Taurus, Gemini, Cancer, then round again).
int elementOf(int sign) => (sign - 1) % 4;

/// One planet in one of the other charts (Moon chart, Navamsa, D7, D10), with its reading.
class ChartPlanet {
  const ChartPlanet({required this.key, required this.name, required this.sign, required this.house, required this.retrograde, this.meaning});
  final String key;
  final Named name;
  final SignRef sign;
  final int house;
  final bool retrograde;
  final Meaning? meaning;

  factory ChartPlanet.fromJson(Map<String, dynamic> j) => ChartPlanet(
        key: j['key'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        sign: SignRef.fromJson(j['sign'] as Map<String, dynamic>),
        house: j['house'] as int,
        retrograde: j['retrograde'] as bool,
        meaning: Meaning.fromJson(j['meaning']),
      );
}

/// Another chart of the same person, with a reading for each planet in it.
class ChartKindData {
  const ChartKindData({required this.kind, required this.lagna, required this.planets, this.lagnaMeaning});
  final String kind; // moon | navamsa | saptamsa | dashamsa
  final SignRef lagna; // the first house's sign (for the Moon chart, the Moon's sign)
  final Meaning? lagnaMeaning; // not for the Moon chart
  final List<ChartPlanet> planets;

  factory ChartKindData.fromJson(Map<String, dynamic> j) => ChartKindData(
        kind: j['kind'] as String,
        lagna: SignRef.fromJson(j['lagna'] as Map<String, dynamic>),
        lagnaMeaning: Meaning.fromJson(j['lagna_meaning']),
        planets: [for (final p in j['planets'] as List) ChartPlanet.fromJson(p as Map<String, dynamic>)],
      );
}
