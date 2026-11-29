/// One thing that happens in the sky ahead, and what it means for this person.
class SkyEvent {
  const SkyEvent({required this.id, required this.kind, this.planet, required this.when, required this.sign, required this.signEn, required this.signHi, this.house, required this.titleEn, required this.titleHi, this.meaningEn, this.meaningHi});
  final String id;
  final String kind; // ingress, retrograde, direct, new_moon, full_moon
  final String? planet; // Sun, Mars ...; null for a new or full moon
  final DateTime when; // UTC
  final int sign; // the sign it is in after the event, 1..12
  final String signEn, signHi;
  final int? house; // counted from the person's Moon sign; null without a birth profile
  final String titleEn, titleHi;
  final String? meaningEn, meaningHi;

  bool get isMoon => kind == 'new_moon' || kind == 'full_moon';
  bool get isStation => kind == 'retrograde' || kind == 'direct';
  String title(String lang) => lang == 'hi' ? titleHi : titleEn;
  String signName(String lang) => lang == 'hi' ? signHi : signEn;
  String? meaning(String lang) => lang == 'hi' ? meaningHi : meaningEn;

  factory SkyEvent.fromJson(Map<String, dynamic> j) {
    final title = j['title'] as Map, sign = j['sign_name'] as Map, meaning = j['meaning'] as Map?;
    return SkyEvent(
      id: j['id'] as String,
      kind: j['kind'] as String,
      planet: j['planet'] as String?,
      when: DateTime.parse(j['when'] as String).toUtc(),
      sign: j['sign'] as int,
      signEn: sign['en'] as String,
      signHi: sign['hi'] as String,
      house: j['house'] as int?,
      titleEn: title['en'] as String,
      titleHi: title['hi'] as String,
      meaningEn: meaning?['en'] as String?,
      meaningHi: meaning?['hi'] as String?,
    );
  }
}

class SkyEvents {
  const SkyEvents({required this.moonSign, required this.events});
  final int? moonSign; // null until there is a birth profile
  final List<SkyEvent> events; // soonest first

  factory SkyEvents.fromJson(Map<String, dynamic> j) => SkyEvents(
        moonSign: j['moon_sign'] as int?,
        events: [for (final e in j['events'] as List) SkyEvent.fromJson(e as Map<String, dynamic>)],
      );
}
