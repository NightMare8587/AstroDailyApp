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

class KPlanet {
  const KPlanet({required this.key, required this.name, required this.sign, required this.degree, required this.nakshatra, required this.pada, required this.house, required this.retrograde, required this.navamsaSign, required this.saptamsaSign, required this.dashamsaSign, this.dignity, this.meaning});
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

/// One running period (main, sub or sub-sub) of the Vimshottari system.
class KPeriod {
  const KPeriod({required this.lord, required this.start, required this.end});
  final Named lord;

  /// The first and last day of the period, as dates in the birth place's own time zone (so the day shown is the day
  /// the server means, whatever zone the phone is in). Held as UTC midnights; only year, month and day matter.
  final DateTime start;
  final DateTime end;

  static DateTime _day(String iso) => DateTime.utc(int.parse(iso.substring(0, 4)), int.parse(iso.substring(5, 7)), int.parse(iso.substring(8, 10)));

  factory KPeriod.fromJson(Map<String, dynamic> j) => KPeriod(
        lord: Named.fromJson(j['lord'] as Map<String, dynamic>),
        start: _day(j['start'] as String),
        end: _day(j['end'] as String),
      );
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
  const Kundli({required this.lagna, required this.planets, required this.dasha});
  final KLagna lagna;
  final List<KPlanet> planets;
  final KDasha dasha;

  KPlanet planet(String key) => planets.firstWhere((p) => p.key == key);

  factory Kundli.fromJson(Map<String, dynamic> j) => Kundli(
        lagna: KLagna.fromJson(j['lagna'] as Map<String, dynamic>),
        planets: (j['planets'] as List).map((e) => KPlanet.fromJson(e as Map<String, dynamic>)).toList(),
        dasha: KDasha.fromJson(j['dasha'] as Map<String, dynamic>),
      );
}

/// The element of a sign: 0 fire, 1 earth, 2 air, 3 water (Aries, Taurus, Gemini, Cancer, then round again).
int elementOf(int sign) => (sign - 1) % 4;
