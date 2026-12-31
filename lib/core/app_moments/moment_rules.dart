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

/// All timing/eligibility rules for in-app rating, in-app updates and the home-screen widget offer. No Flutter or plugin imports.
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
  static const widgetOfferOpens = 3; // or the second open, on a later day than the first
  static const widgetOfferWait = Duration(days: 14);
  static const widgetOfferRefusals = 2; // after this many, never again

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
        lastWidgetOfferAt: date(j['last_widget_offer_at']),
        widgetRefusals: (j['widget_refusals'] as num?)?.toInt() ?? 0,
        widgetAddPending: j['widget_add_pending'] == true,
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
        'last_widget_offer_at': s.lastWidgetOfferAt?.toIso8601String(),
        'widget_refusals': s.widgetRefusals,
        'widget_add_pending': s.widgetAddPending,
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

  /// Whether the app may bring up the widget offer by itself now. Where the widgets already are on the home screen is
  /// the caller's to check. People who opened the app many times before this existed qualify at once.
  Future<bool> canOfferWidget() async {
    final s = await _load();
    final now = _clock();
    final first = s.firstOpen;
    if (first == null) return false;
    final laterDay = _day(now).isAfter(_day(first));
    if (s.opens < widgetOfferOpens && !(s.opens == widgetOfferOpens - 1 && laterDay)) return false;
    if (s.widgetRefusals >= widgetOfferRefusals) return false;
    final last = s.lastWidgetOfferAt;
    return last == null || now.difference(last) >= widgetOfferWait;
  }

  /// The offer is on screen: whatever happens next, it is not shown again for a while.
  Future<void> markWidgetOffered() async {
    final s = await _load();
    s.lastWidgetOfferAt = _clock();
    await _save(s);
  }

  /// "Not now", or the sheet was closed.
  Future<void> markWidgetRefused() async {
    final s = await _load();
    s.lastWidgetOfferAt = _clock();
    s.widgetRefusals += 1;
    await _save(s);
  }

  /// "Add" was tapped on the sheet the app brought up. Whether a widget really landed is seen later: Android's own
  /// prompt can be cancelled.
  Future<void> markWidgetAsked() async {
    final s = await _load();
    s.widgetAddPending = true;
    await _save(s);
  }

  /// One of our widgets is on the home screen: nothing is owed for that "Add".
  Future<void> markWidgetPlaced() async {
    final s = await _load();
    if (!s.widgetAddPending) return;
    s.widgetAddPending = false;
    await _save(s);
  }

  /// At the next time the offer is due and no widget is there: that "Add" counts as one refusal, once. The wait already
  /// ran from the offer, so it does not start again. True when it changed anything.
  Future<bool> settleWidgetAdd() async {
    final s = await _load();
    if (!s.widgetAddPending) return false;
    s.widgetAddPending = false;
    s.widgetRefusals += 1;
    await _save(s);
    return true;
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
    this.lastWidgetOfferAt,
    this.widgetRefusals = 0,
    this.widgetAddPending = false,
  }) : days = days ?? <String>{};

  DateTime? firstOpen;
  final Set<String> days;
  int opens;
  int dhruvReads;
  DateTime? lastReviewAt;
  String? lastReviewVersion;
  DateTime? lastUpdateOfferAt;
  DateTime? lastWidgetOfferAt;
  int widgetRefusals;
  bool widgetAddPending;
}
