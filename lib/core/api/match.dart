import 'kundli.dart';
import 'models.dart';

/// One of the two people in a match: their Moon sign and birth star.
class MatchPerson {
  const MatchPerson({required this.label, required this.isYou, required this.moonSign, required this.nakshatra});
  final String label;
  final bool isYou;
  final SignRef moonSign;
  final SignRef nakshatra;

  factory MatchPerson.fromJson(Map<String, dynamic> j) => MatchPerson(
        label: j['label'] as String,
        isYou: j['is_you'] as bool,
        moonSign: SignRef.fromJson(j['moon_sign'] as Map<String, dynamic>),
        nakshatra: SignRef.fromJson(j['nakshatra'] as Map<String, dynamic>),
      );
}

/// One of the eight parts of the 36-point match.
class MatchPart {
  const MatchPart({required this.key, required this.name, required this.about, required this.points, required this.max, required this.a, required this.b});
  final String key; // varna, vashya, tara, yoni, graha_maitri, gana, bhakoot, nadi
  final Named name;
  final Named about;
  final double points;
  final int max;
  final Named a; // the first person in the current match order
  final Named b;

  factory MatchPart.fromJson(Map<String, dynamic> j) => MatchPart(
        key: j['key'] as String,
        name: Named.fromJson(j['name'] as Map<String, dynamic>),
        about: Named.fromJson(j['about'] as Map<String, dynamic>),
        points: (j['points'] as num).toDouble(),
        max: j['max'] as int,
        a: Named.fromJson(j['a'] as Map<String, dynamic>),
        b: Named.fromJson(j['b'] as Map<String, dynamic>),
      );
}

class MatchResult {
  const MatchResult({required this.a, required this.b, required this.total, required this.max, required this.bandText, required this.parts});
  final MatchPerson a;
  final MatchPerson b;
  final double total;
  final int max;
  final Named bandText;
  final List<MatchPart> parts;

  factory MatchResult.fromJson(Map<String, dynamic> j) => MatchResult(
        a: MatchPerson.fromJson(j['a'] as Map<String, dynamic>),
        b: MatchPerson.fromJson(j['b'] as Map<String, dynamic>),
        total: (j['total'] as num).toDouble(),
        max: j['max'] as int,
        bandText: Named.fromJson(j['band_text'] as Map<String, dynamic>),
        parts: [for (final p in j['parts'] as List) MatchPart.fromJson(p as Map<String, dynamic>)],
      );
}
