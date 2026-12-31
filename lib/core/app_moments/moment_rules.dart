import 'dart:convert';

/// Why a good moment is being offered to the Play in-app review API.
enum ReviewTrigger { dayLiked, dhruvReplyRead, japaDone, solarReturn }

/// What kind of Play in-app update should be offered, if any.
enum UpdateOffer { none, flexible, immediate }

/// What the server says about this build: nothing special, offer the update soon, or it must update.
enum UpdateMode { none, soft, hard }

/// Small persistence contract so the rules stay pure and tests can inject memory storage.
abstract class MomentStorage {
  Future<String?> read();
  Future<void> write(String value);
}

/// All timing/eligibility rules for in-app rating and in-app updates. No Flutter or plugin imports.
class MomentRules {
  MomentRules(this._clock, this._storage);

  final DateTime Function() _clock;
  final MomentStorage _storage;

  static const reviewMinDaysSinceFirstOpen = 3;
  static const reviewMinDistinctDays = 3;
  static const reviewMinOpens = 5;
  static const reviewCooldown = Duration(days: 90);
  static const dhruvRepliesBeforeReview = 3;
  static const updateMinStalenessDays = 2;
  static const updateCooldown = Duration(days: 3);
  static const solarMinStay = Duration(seconds: 5);
  static const updateMinUse = Duration(seconds: 30);

  Future<_MomentState> _load() async {
    final raw = await _storage.read();
    if (raw == null || raw.isEmpty) return _MomentState();
    try {
      final j = jsonDecode(raw);
      if (j is! Map) return _MomentState();
      final days = <String>{};
      if (j['days'] is List) {
        for (final d in j['days'] as List) {
          if (d is String) days.add(d);
        }
      }
      DateTime? date(Object? v) => v is String ? DateTime.tryParse(v) : null;
      return _MomentState(
        firstOpen: date(j['first_open']),
        days: days,
        opens: (j['opens'] as num?)?.toInt() ?? 0,
        dhruvReads: (j['dhruv_reads'] as num?)?.toInt() ?? 0,
        lastReviewAt: date(j['last_review_at']),
        lastReviewVersion: j['last_review_version'] is String ? j['last_review_version'] as String : null,
        lastUpdateOfferAt: date(j['last_update_offer_at']),
      );
    } catch (_) {
      return _MomentState();
    }
  }

  Future<void> _save(_MomentState s) => _storage.write(jsonEncode({
        'first_open': s.firstOpen?.toIso8601String(),
        'days': s.days.toList(),
        'opens': s.opens,
        'dhruv_reads': s.dhruvReads,
        'last_review_at': s.lastReviewAt?.toIso8601String(),
        'last_review_version': s.lastReviewVersion,
        'last_update_offer_at': s.lastUpdateOfferAt?.toIso8601String(),
      }));

  static String _dayKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  static DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

  /// Records one app open (call once per process launch). Opens on distinct local days are counted separately.
  Future<void> recordOpen() async {
    final s = await _load();
    final now = _clock();
    s.firstOpen ??= now;
    s.days.add(_dayKey(now));
    s.opens += 1;
    await _save(s);
  }

  /// Whether the current good moment may show the Play in-app review prompt. Does not consume the cooldown/version;
  /// call [markReviewRequested] right before actually asking Play.
  Future<bool> canAskReview({
    required ReviewTrigger trigger,
    required String version,
    bool blocked = false,
  }) async {
    final s = await _load();
    final now = _clock();
    if (trigger == ReviewTrigger.dhruvReplyRead) {
      s.dhruvReads += 1;
      await _save(s);
    }
    if (blocked) return false;
    final first = s.firstOpen;
    if (first == null) return false;
    if (_day(now).difference(_day(first)).inDays < reviewMinDaysSinceFirstOpen) return false;
    if (s.days.length < reviewMinDistinctDays) return false;
    if (s.opens < reviewMinOpens) return false;
    if (trigger == ReviewTrigger.dhruvReplyRead && s.dhruvReads < dhruvRepliesBeforeReview) return false;
    if (s.lastReviewVersion == version) return false;
    final last = s.lastReviewAt;
    if (last != null && now.difference(last) < reviewCooldown) return false;
    return true;
  }

  /// Records that the review prompt was requested for this app version, starting both the 90-day cooldown and the
  /// once-per-version rule.
  Future<void> markReviewRequested({required String version}) async {
    final s = await _load();
    s.lastReviewAt = _clock();
    s.lastReviewVersion = version;
    await _save(s);
  }

  /// Decides whether an update found by a quiet Play check should be offered now. Does not consume the 3-day offer
  /// cooldown; call [markUpdateOffered] when the offer is actually shown.
  Future<UpdateOffer> decideUpdate({
    required bool available,
    required int? stalenessDays,
    required bool immediateAllowed,
    required bool flexibleAllowed,
    required int priority,
    bool soft = false, // the server asked for it: no waiting days, and always the flexible kind
  }) async {
    if (!available) return UpdateOffer.none;
    if (!soft && (stalenessDays == null || stalenessDays < updateMinStalenessDays)) return UpdateOffer.none;
    final s = await _load();
    final last = s.lastUpdateOfferAt;
    if (last != null && _clock().difference(last) < updateCooldown) return UpdateOffer.none;
    if (!soft && priority == 5 && immediateAllowed) return UpdateOffer.immediate;
    if (flexibleAllowed) return UpdateOffer.flexible;
    return UpdateOffer.none;
  }

  Future<void> markUpdateOffered() async {
    final s = await _load();
    s.lastUpdateOfferAt = _clock();
    await _save(s);
  }
}

class _MomentState {
  _MomentState({
    this.firstOpen,
    Set<String>? days,
    this.opens = 0,
    this.dhruvReads = 0,
    this.lastReviewAt,
    this.lastReviewVersion,
    this.lastUpdateOfferAt,
  }) : days = days ?? <String>{};

  DateTime? firstOpen;
  final Set<String> days;
  int opens;
  int dhruvReads;
  DateTime? lastReviewAt;
  String? lastReviewVersion;
  DateTime? lastUpdateOfferAt;
}
