/// One recording of the Sounds library. [url] is empty while it is locked for this account.
class SoundTrack {
  const SoundTrack({required this.id, required this.scene, this.art = 'nature', required this.titleEn, required this.titleHi, required this.premium, required this.locked, this.url, this.credit});
  final int id;
  final String scene; // sleep, focus, calm
  final String art; // rain, ocean, forest, fire, nature: the picture drawn for it
  final String titleEn, titleHi;
  final bool premium, locked;
  final String? url;
  final String? credit;

  String title(String lang) => lang == 'hi' ? titleHi : titleEn;

  factory SoundTrack.fromJson(Map<String, dynamic> j) => SoundTrack(
        id: j['id'] as int,
        scene: j['scene'] as String,
        art: j['art'] as String? ?? 'nature',
        titleEn: (j['title'] as Map)['en'] as String,
        titleHi: (j['title'] as Map)['hi'] as String,
        premium: j['premium'] as bool,
        locked: j['locked'] as bool,
        url: j['url'] as String?,
        credit: j['credit'] as String?,
      );
}
