import 'daily_cards.dart';
/// Plain data classes for the part of the API the app reads. Parsing is strict about what the screens
/// need and relaxed about the rest, so a new field on the server never breaks an old app.
class Named {
  const Named(this.en, this.hi);
  final String en;
  final String hi;
  String of(String lang) => lang == 'hi' && hi.isNotEmpty ? hi : en;

  factory Named.fromJson(Map<String, dynamic> j) => Named(j['en'] as String, (j['hi'] ?? '') as String);
}

/// The country the app started in: its places are shown with their state, everyone else's with their country.
const homeCountry = 'IN';

/// A place from the server's search (GeoNames). Only what the app needs is kept.
class Place {
  const Place({
    required this.id,
    required this.name,
    this.nameHi,
    this.state,
    this.district,
    this.latitude,
    this.longitude,
    this.countryCode,
    this.countryName,
    this.countryNameHi,
    this.approximate = false,
  });
  final int id;
  final String name;
  final String? nameHi;
  final String? state;
  final String? district;
  final double? latitude;
  final double? longitude;
  final String? countryCode; // two letters; null when saved by an older app (then it is in India)
  final String? countryName; // null from an older server
  final String? countryNameHi;
  final bool approximate; // only stands in for the country or state someone was born in

  bool get abroad => countryCode != null && countryCode != homeCountry;

  String? countryIn(String lang) => lang == 'hi' && (countryNameHi ?? '').isNotEmpty ? countryNameHi : countryName;

  String nameIn(String lang) => lang == 'hi' && (nameHi ?? '').isNotEmpty ? nameHi! : name;

  static const _stateHi = {
    'Andhra Pradesh': 'आंध्र प्रदेश', 'Arunachal Pradesh': 'अरुणाचल प्रदेश', 'Assam': 'असम', 'Bihar': 'बिहार',
    'Chhattisgarh': 'छत्तीसगढ़', 'Goa': 'गोवा', 'Gujarat': 'गुजरात', 'Haryana': 'हरियाणा',
    'Himachal Pradesh': 'हिमाचल प्रदेश', 'Jharkhand': 'झारखंड', 'Karnataka': 'कर्नाटक', 'Kerala': 'केरल',
    'Madhya Pradesh': 'मध्य प्रदेश', 'Maharashtra': 'महाराष्ट्र', 'Manipur': 'मणिपुर', 'Meghalaya': 'मेघालय',
    'Mizoram': 'मिज़ोरम', 'Nagaland': 'नागालैंड', 'Odisha': 'ओडिशा', 'Punjab': 'पंजाब', 'Rajasthan': 'राजस्थान',
    'Sikkim': 'सिक्किम', 'Tamil Nadu': 'तमिलनाडु', 'Telangana': 'तेलंगाना', 'Tripura': 'त्रिपुरा',
    'Uttar Pradesh': 'उत्तर प्रदेश', 'Uttarakhand': 'उत्तराखंड', 'West Bengal': 'पश्चिम बंगाल',
    'Andaman and Nicobar Islands': 'अंडमान और निकोबार द्वीपसमूह', 'Chandigarh': 'चंडीगढ़',
    'Dadra and Nagar Haveli and Daman and Diu': 'दादरा और नगर हवेली और दमन और दीव', 'Delhi': 'दिल्ली',
    'Jammu and Kashmir': 'जम्मू और कश्मीर', 'Ladakh': 'लद्दाख', 'Lakshadweep': 'लक्षद्वीप', 'Puducherry': 'पुदुचेरी',
  };

  /// The state name in the reader's language when we know it.
  String? stateName(String lang) {
    if (state == null || state!.isEmpty) return null;
    return lang == 'hi' ? (_stateHi[state!] ?? state) : state;
  }

  /// "Pune, Maharashtra" (the state helps tell the many places that share a name apart), or "London, United Kingdom".
  String label(String lang) {
    final name = nameIn(lang);
    final area = (abroad ? countryIn(lang) : null) ?? stateName(lang);
    return area == null || (abroad && area == name) ? name : '$name, $area';
  }

  /// Second line in a list, when it adds something: the district, or the state outside India.
  String? detail() {
    final d = abroad && countryName != null ? state : district;
    return (d == null || d.isEmpty || d == name) ? null : d;
  }

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as int,
        name: j['name'] as String,
        nameHi: j['name_hi'] as String?,
        state: j['state'] as String?,
        district: j['district'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        countryCode: j['country_code'] as String?,
        countryName: j['country_name'] as String?,
        countryNameHi: j['country_name_hi'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'name_hi': nameHi, 'state': state, 'district': district,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'country_code': ?countryCode,
        'country_name': ?countryName,
        'country_name_hi': ?countryNameHi,
      };
}

/// A country to choose for someone who does not know their birth place. [placeId] is the place that stands in for it.
class PlaceCountry {
  const PlaceCountry({required this.code, required this.name, this.nameHi, required this.placeId});
  final String code;
  final String name;
  final String? nameHi;
  final int placeId;

  String nameIn(String lang) => lang == 'hi' && (nameHi ?? '').isNotEmpty ? nameHi! : name;

  factory PlaceCountry.fromJson(Map<String, dynamic> j) =>
      PlaceCountry(code: j['code'] as String, name: j['name'] as String, nameHi: j['name_hi'] as String?, placeId: j['place_id'] as int);
}

/// A state (or province) of a country, with the place that stands in for it.
class PlaceState {
  const PlaceState({required this.name, required this.placeId});
  final String name;
  final int placeId;

  String nameIn(String lang) => lang == 'hi' ? (Place._stateHi[name] ?? name) : name;

  factory PlaceState.fromJson(Map<String, dynamic> j) => PlaceState(name: j['name'] as String, placeId: j['place_id'] as int);
}

/// The birth place of someone who knows only the country, or the country and the state.
Place approximatePlace(PlaceCountry country, PlaceState? state) => state == null
    ? Place(id: country.placeId, name: country.name, nameHi: country.nameHi, countryCode: country.code, approximate: true)
    : Place(
        id: state.placeId,
        name: state.name,
        nameHi: state.nameIn('hi'),
        countryCode: country.code,
        countryName: country.name,
        countryNameHi: country.nameHi,
        approximate: true,
      );

/// The answer to "Which astrology do you follow?", asked at sign-up outside India. [wire] is what the server calls it.
enum AstrologyKnown {
  vedic('vedic'),
  western('western'),
  notSure('not_sure');

  const AstrologyKnown(this.wire);
  final String wire;
}

/// What a place search found. [similar]: nothing starts with what was typed, these are only spelled like it.
typedef PlaceMatches = ({List<Place> places, bool similar});

class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    this.name,
    this.firstName,
    this.lastName,
    this.dateOfBirth,
    this.gender,
    this.onboarded = false,
    this.language = 'en',
    this.consentVersion,
    this.homePlace,
    this.openStart = false,
    this.earlyPaywall = false,
    this.hardPaywall = false,
    this.locked = false,
  });
  final String id;
  final String email;
  final String? name; // the Google name: only a suggestion for the setup page
  final String? firstName;
  final String? lastName;
  final String? dateOfBirth; // YYYY-MM-DD
  final String? gender; // female | male | other | null
  final bool onboarded; // first name, last name and birth date are filled in
  final String language;
  final String? consentVersion; // null until the privacy terms are accepted
  final Place? homePlace;
  final bool openStart;
  final bool earlyPaywall;
  final bool hardPaywall; // a new account that needs a trial or subscription after one free answer
  final bool locked; // [hardPaywall], and nothing is running right now

  bool get consented => consentVersion != null;

  /// A friendly first name for greetings, falling back to the part of the email before the @.
  String get displayName {
    if (firstName != null && firstName!.trim().isNotEmpty) return firstName!.trim();
    return (name != null && name!.trim().isNotEmpty) ? name!.trim() : email.split('@').first;
  }

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        email: j['email'] as String,
        name: j['name'] as String?,
        firstName: j['first_name'] as String?,
        lastName: j['last_name'] as String?,
        dateOfBirth: j['date_of_birth'] as String?,
        gender: j['gender'] as String?,
        onboarded: (j['onboarded'] ?? false) as bool,
        language: (j['language'] ?? 'en') as String,
        consentVersion: j['consent_version'] as String?,
        homePlace: j['home_place'] == null ? null : Place.fromJson(j['home_place'] as Map<String, dynamic>),
        openStart: j['open_start'] == true,
        earlyPaywall: j['early_paywall'] == true,
        hardPaywall: (j['hard_paywall'] ?? false) as bool, // an older server sends neither
        locked: (j['locked'] ?? false) as bool,
      );

  AppUser withAccess({required bool hardPaywall, required bool locked}) =>
      AppUser.fromJson({...toJson(), 'hard_paywall': hardPaywall, 'locked': locked});

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'name': name,
        'first_name': firstName,
        'last_name': lastName,
        'date_of_birth': dateOfBirth,
        'gender': gender,
        'onboarded': onboarded,
        'language': language,
        'consent_version': consentVersion,
        'home_place': homePlace?.toJson(),
        'open_start': openStart,
        'early_paywall': earlyPaywall,
        'hard_paywall': hardPaywall,
        'locked': locked,
      };
}

class BirthProfile {
  const BirthProfile({
    required this.id,
    required this.label,
    required this.birthDate,
    this.birthTime,
    this.placeName,
    this.moonSign,
    this.nakshatra,
    this.pada,
    this.placeApproximate = false,
    this.placeId,
    this.relation,
  });
  final String id;
  final String label;
  final String birthDate; // YYYY-MM-DD
  final String? birthTime; // HH:MM, null when the person does not know it
  final String? placeName;
  final int? moonSign; // 1..12
  final int? nakshatra; // 1..27, only with a birth time
  final int? pada;
  final bool placeApproximate; // only the country or state of birth is known
  final int? placeId; // null when the place is no longer in the server's list
  final String? relation; // "mother", "friend"…: null when not said; a newer server may send one this app does not know

  bool get timeKnown => birthTime != null;

  /// The rising sign, the houses and what depends on them need both the time and the city of birth.
  bool get exact => timeKnown && !placeApproximate;

  factory BirthProfile.fromJson(Map<String, dynamic> j) => BirthProfile(
        id: j['id'] as String,
        label: j['label'] as String,
        birthDate: j['birth_date'] as String,
        birthTime: (j['birth_time'] as String?)?.substring(0, 5),
        placeName: j['place_name'] as String?,
        moonSign: j['moon_sign'] as int?,
        nakshatra: j['nakshatra'] as int?,
        pada: j['pada'] as int?,
        placeApproximate: j['birth_place_approximate'] == true, // older servers do not send it
        placeId: j['place_id'] as int?,
        relation: j['relation'] is String ? j['relation'] as String : null, // older servers do not send it
      );
}

/// Which of the two possible signs a first name points to (by its first syllable).
class NameHint {
  const NameHint({required this.syllable, required this.sign});
  final String syllable;
  final int sign; // 1..12

  factory NameHint.fromJson(Map<String, dynamic> j) => NameHint(syllable: j['syllable'] as String, sign: j['sign'] as int);
}

/// What the server worked out about the Moon sign from the birth details (nothing is saved by asking).
class MoonSignCheck {
  const MoonSignCheck({required this.candidates, required this.needsChoice, this.moonSign, this.nameHint});
  final List<int> candidates; // one sign, or two when the Moon changed sign on the birth date
  final bool needsChoice;
  final int? moonSign; // set when certain
  final NameHint? nameHint;

  factory MoonSignCheck.fromJson(Map<String, dynamic> j) => MoonSignCheck(
        candidates: (j['candidates'] as List).cast<int>(),
        needsChoice: j['needs_choice'] as bool,
        moonSign: j['moon_sign'] as int?,
        nameHint: j['name_hint'] == null ? null : NameHint.fromJson(j['name_hint'] as Map<String, dynamic>),
      );
}

class Area {
  const Area(this.key, this.name, this.score);
  final String key;
  final Named name;
  final int score;

  factory Area.fromJson(Map<String, dynamic> j) =>
      Area(j['key'] as String, Named.fromJson(j['name'] as Map<String, dynamic>), j['score'] as int);
}

class Suggestion {
  const Suggestion({required this.id, required this.reason, this.text, this.textLang});
  final String id;
  final String reason; // the engine's own English wording, always present
  final String? text; // reviewed library wording, when there is some
  final String? textLang;

  /// What to show: library wording when we have it, else the engine's English.
  String get display => text ?? reason;

  factory Suggestion.fromJson(Map<String, dynamic> j) => Suggestion(
        id: j['id'] as String,
        reason: j['reason'] as String,
        text: j['text'] as String?,
        textLang: j['text_lang'] as String?,
      );
}

class TimeWindow {
  const TimeWindow({required this.label, required this.start, required this.end, this.reason});
  final String label;
  final String? reason; // why the window is good (or to go easy in), in the server's words
  final String start; // "HH:MM" at the card's location
  final String end;

  /// The API sends ISO times with the location's offset. The clock digits are already local to that
  /// place, so read them straight from the text instead of converting to the phone's time zone.
  static String _clock(String iso) {
    final m = RegExp(r'T(\d{2}:\d{2})').firstMatch(iso);
    return m?.group(1) ?? iso;
  }

  factory TimeWindow.fromJson(Map<String, dynamic> j) =>
      TimeWindow(label: j['label'] as String, start: _clock(j['start'] as String), end: _clock(j['end'] as String), reason: j['reason'] as String?);

  static TimeWindow? tryRahuKaal(Object? value) {
    if (value case {'start': final String start, 'end': final String end}
        when start.isNotEmpty && end.isNotEmpty) {
      return TimeWindow(label: 'Rahu Kaal', start: _clock(start), end: _clock(end));
    }
    return null;
  }

  String get range => '$start–$end';
}

enum ForYouLevel { good, normal, finish }

/// One person's own line for the day, worded by the server in the request's language.
class ForYou {
  const ForYou({required this.level, required this.headline, required this.reasons, required this.names});
  final ForYouLevel level;
  final String headline;
  final List<({bool good, String text})> reasons;
  final String names; // the traditional names of the checks

  /// An extra on the card: missing or unexpected is null, never an error.
  static ForYou? tryParse(Object? json) {
    try {
      final j = json as Map<String, dynamic>;
      final headline = (j['headline'] as String).trim();
      final reasons = [for (final r in j['reasons'] as List) (good: (r as Map)['good'] as bool, text: r['text'] as String)];
      if (headline.isEmpty || reasons.isEmpty) return null;
      return ForYou(
        level: ForYouLevel.values.byName(j['level'] as String),
        headline: headline,
        reasons: reasons,
        names: j['names'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

class PanchangBrief {
  const PanchangBrief({required this.tithi, required this.paksha, required this.nakshatra, required this.yoga});
  final Named tithi;
  final String? paksha;
  final Named nakshatra;
  final Named yoga;

  factory PanchangBrief.fromJson(Map<String, dynamic> j) => PanchangBrief(
        tithi: Named.fromJson(j['tithi'] as Map<String, dynamic>),
        paksha: (j['tithi'] as Map<String, dynamic>)['paksha'] as String?,
        nakshatra: Named.fromJson(j['nakshatra'] as Map<String, dynamic>),
        yoga: Named.fromJson(j['yoga'] as Map<String, dynamic>),
      );
}

class DayCard {
  const DayCard({
    required this.date,
    required this.rashi,
    required this.rashiName,
    required this.score,
    required this.areas,
    required this.dos,
    required this.donts,
    required this.best,
    required this.avoid,
    required this.panchang,
    required this.placeName,
    required this.translated,
    required this.textLanguage,
    required this.disclaimer,
    this.windowsLocked = false,
    this.dailyCards = const [],
    this.forYou,
    this.publicRahuKaal,
  });

  final String date;
  final List<DailyCard> dailyCards; // empty from an older server
  final ForYou? forYou; // the person's own line; null by Moon sign, without a birth star and from an older server
  final TimeWindow? publicRahuKaal;
  final bool windowsLocked; // the good and go-easy times are for paying users
  final int? rashi;
  final Named? rashiName;
  final int score; // 1..5
  final List<Area> areas;
  final List<Suggestion> dos;
  final List<Suggestion> donts;
  final List<TimeWindow> best;
  final List<TimeWindow> avoid;
  final PanchangBrief panchang;
  final String? placeName;
  final bool translated;
  final String textLanguage;
  final Named disclaimer;

  factory DayCard.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
        (j[k] as List).map((e) => f(e as Map<String, dynamic>)).toList();
    final subject = j['subject'] as Map<String, dynamic>;
    final windows = j['windows'] as Map<String, dynamic>;
    return DayCard(
      date: j['date'] as String,
      windowsLocked: j['windows_locked'] as bool? ?? false,
      rashi: subject['rashi'] as int?,
      rashiName: subject['rashi_name'] == null ? null : Named.fromJson(subject['rashi_name'] as Map<String, dynamic>),
      score: j['score'] as int,
      areas: list('areas', Area.fromJson),
      dos: list('dos', Suggestion.fromJson),
      donts: list('donts', Suggestion.fromJson),
      best: (windows['best'] as List).map((e) => TimeWindow.fromJson(e as Map<String, dynamic>)).toList(),
      avoid: (windows['avoid'] as List).map((e) => TimeWindow.fromJson(e as Map<String, dynamic>)).toList(),
      panchang: PanchangBrief.fromJson(j['panchang'] as Map<String, dynamic>),
      placeName: (j['location'] as Map<String, dynamic>)['place_name'] as String?,
      translated: j['translated'] as bool,
      textLanguage: j['text_language'] as String,
      disclaimer: Named.fromJson(j['disclaimer'] as Map<String, dynamic>),
      dailyCards: DailyCard.listFrom(j['daily_cards']),
      forYou: ForYou.tryParse(j['for_you']),
      publicRahuKaal: TimeWindow.tryRahuKaal(j['rahu_kaal']),
    );
  }

  /// The one avoid-time people know best, else the first listed.
  TimeWindow? get rahuKaal =>
      avoid.where((w) => w.label == 'Rahu Kaal' || w.label == 'राहु काल').firstOrNull ??
      publicRahuKaal ?? avoid.firstOrNull;
}

/// The 12 Moon signs, in order (rashi 1 = Aries / Mesha), with Hindi names.
const moonSigns = <Named>[
  Named('Aries', 'मेष'),
  Named('Taurus', 'वृषभ'),
  Named('Gemini', 'मिथुन'),
  Named('Cancer', 'कर्क'),
  Named('Leo', 'सिंह'),
  Named('Virgo', 'कन्या'),
  Named('Libra', 'तुला'),
  Named('Scorpio', 'वृश्चिक'),
  Named('Sagittarius', 'धनु'),
  Named('Capricorn', 'मकर'),
  Named('Aquarius', 'कुंभ'),
  Named('Pisces', 'मीन'),
];
