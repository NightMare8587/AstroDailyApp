import 'dart:convert';
import 'dart:math';

/// Persists discovery state as a single JSON string.
abstract class DiscoveryStorage {
  Future<String?> read();
  Future<void> write(String value);
}

typedef DiscoveryClock = DateTime Function();

/// Canonical identifiers for features surfaced in Explore, Dhruv bubble, and discovery notifications.
class DiscoveryFeature {
  static const fasts = 'fasts';
  static const festival = 'festival';
  static const solar = 'solar';
  static const match = 'match';
  static const week = 'week';
  static const muhurta = 'muhurta';
  static const dateCheck = 'date_check';
  static const yogas = 'yogas';
  static const dasha = 'dasha';
  static const sky = 'sky';
  static const worship = 'worship';
  static const sounds = 'sounds';
  static const dhruvVoice = 'dhruv_voice';
  static const dhruvPhoto = 'dhruv_photo';

  /// Group 2: high-value never-opened features.
  static const group2 = [solar, match, week, muhurta];

  /// Group 3: secondary never-opened features.
  static const group3 = [
    dateCheck,
    yogas,
    dasha,
    sky,
    worship,
    sounds,
    dhruvVoice,
    dhruvPhoto,
  ];

  /// Group 4: everything eligible for 14-day rediscovery once opened.
  static const allRediscoverable = [
    fasts,
    festival,
    ...group2,
    ...group3,
  ];

  /// Subset eligible for weekly local discovery notifications while never opened.
  static const notificationEligible = [
    match,
    muhurta,
    dateCheck,
    yogas,
    solar,
  ];

  /// Features whose core flow requires a paid plan for free accounts.
  static const premiumFeatures = {muhurta};
}

/// Time-bound and account context evaluated when selecting a bubble candidate.
class DiscoveryContext {
  const DiscoveryContext({
    this.isPremium = false,
    this.notifiedToday = const {},
    this.fastInDays,
    this.fastName,
    this.fastDateLabel,
    this.hasNewLifePeriod = false,
    this.lifePeriodPlanet,
    this.festivalInDays,
    this.festivalName,
    this.festivalDateLabel,
  });

  final bool isPremium;
  final Set<String> notifiedToday; // features a notification already showed today
  final int? fastInDays;
  final String? fastName;
  final String? fastDateLabel;
  final bool hasNewLifePeriod;
  final String? lifePeriodPlanet;
  final int? festivalInDays;
  final String? festivalName;
  final String? festivalDateLabel;
}

class DiscoveryBubblePick {
  const DiscoveryBubblePick({
    required this.feature,
    required this.group,
    required this.needsPremium,
    required this.context,
  });

  final String feature;
  final int group;
  final bool needsPremium;
  final DiscoveryContext context;
}

class DiscoveryNotificationPlan {
  const DiscoveryNotificationPlan({
    required this.feature,
    required this.scheduledAt,
  });

  final String feature;
  final DateTime scheduledAt;
}

/// Outcome of reconciling pending discovery notification state before planning the next one.
class DiscoveryNotificationSync {
  const DiscoveryNotificationSync({
    required this.cancelExisting,
    this.plan,
  });

  final bool cancelExisting;
  final DiscoveryNotificationPlan? plan;
}

String discoveryDayKey(DateTime dt) =>
    '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

/// Whether a server push [action] (`click_action`) counts as an extra push that should
/// defer same-day discovery notifications: false for daily reminders (`planet:*`), Dhruv
/// chat pushes (`dhruv`), and null or empty actions; true otherwise.
bool isExtraPushAction(String? action) {
  if (action == null || action.isEmpty) return false;
  if (action == 'dhruv' || action.startsWith('planet:')) return false;
  return true;
}

DateTime _parseDayKey(String key) {
  final parts = key.split('-');
  return DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
}

int _dayDiff(DateTime a, DateTime b) =>
    DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

DateTime _addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

class _FeatureRecord {
  const _FeatureRecord({
    this.lastShownAtMs,
    this.lastShownDate,
    this.lastOpenedAtMs,
    this.lastOpenedDate,
    this.lastDismissedDate,
    this.dismissCount = 0,
    this.notifIgnoredCount = 0,
  });

  final int? lastShownAtMs;
  final String? lastShownDate;
  final int? lastOpenedAtMs;
  final String? lastOpenedDate;
  final String? lastDismissedDate;
  final int dismissCount;
  final int notifIgnoredCount;

  bool get everOpened => lastOpenedAtMs != null;

  _FeatureRecord copyWith({
    int? lastShownAtMs,
    String? lastShownDate,
    int? lastOpenedAtMs,
    String? lastOpenedDate,
    String? lastDismissedDate,
    bool clearDismiss = false,
    int? dismissCount,
    int? notifIgnoredCount,
  }) =>
      _FeatureRecord(
        lastShownAtMs: lastShownAtMs ?? this.lastShownAtMs,
        lastShownDate: lastShownDate ?? this.lastShownDate,
        lastOpenedAtMs: lastOpenedAtMs ?? this.lastOpenedAtMs,
        lastOpenedDate: lastOpenedDate ?? this.lastOpenedDate,
        lastDismissedDate: clearDismiss ? null : (lastDismissedDate ?? this.lastDismissedDate),
        dismissCount: dismissCount ?? this.dismissCount,
        notifIgnoredCount: notifIgnoredCount ?? this.notifIgnoredCount,
      );

  Map<String, Object?> toJson() => {
        if (lastShownAtMs != null) 'shown_ms': lastShownAtMs,
        if (lastShownDate != null) 'shown_day': lastShownDate,
        if (lastOpenedAtMs != null) 'opened_ms': lastOpenedAtMs,
        if (lastOpenedDate != null) 'opened_day': lastOpenedDate,
        if (lastDismissedDate != null) 'dismissed_day': lastDismissedDate,
        if (dismissCount != 0) 'dismiss_count': dismissCount,
        if (notifIgnoredCount != 0) 'ignored': notifIgnoredCount,
      };

  static _FeatureRecord fromJson(Map<String, dynamic> j) => _FeatureRecord(
        lastShownAtMs: (j['shown_ms'] as num?)?.toInt(),
        lastShownDate: j['shown_day'] as String?,
        lastOpenedAtMs: (j['opened_ms'] as num?)?.toInt(),
        lastOpenedDate: j['opened_day'] as String?,
        lastDismissedDate: j['dismissed_day'] as String?,
        dismissCount: (j['dismiss_count'] as num?)?.toInt() ?? 0,
        notifIgnoredCount: (j['ignored'] as num?)?.toInt() ?? 0,
      );
}

class _DiscoveryState {
  const _DiscoveryState({
    this.lastBubbleDay,
    this.consecutiveDismissals = 0,
    this.quietStartDay,
    this.lastNotificationDay,
    this.pendingNotifFeature,
    this.pendingNotifDay,
    this.pendingNotifAtMs,
    this.extraPushDays = const <String>{},
    this.features = const <String, _FeatureRecord>{},
  });

  final String? lastBubbleDay;
  final int consecutiveDismissals;
  final String? quietStartDay;
  final String? lastNotificationDay;
  final String? pendingNotifFeature;
  final String? pendingNotifDay;
  final int? pendingNotifAtMs;
  final Set<String> extraPushDays;
  final Map<String, _FeatureRecord> features;

  _DiscoveryState copyWith({
    String? lastBubbleDay,
    int? consecutiveDismissals,
    String? quietStartDay,
    bool clearQuiet = false,
    String? lastNotificationDay,
    String? pendingNotifFeature,
    String? pendingNotifDay,
    int? pendingNotifAtMs,
    bool clearPendingNotif = false,
    Set<String>? extraPushDays,
    Map<String, _FeatureRecord>? features,
  }) =>
      _DiscoveryState(
        lastBubbleDay: lastBubbleDay ?? this.lastBubbleDay,
        consecutiveDismissals: consecutiveDismissals ?? this.consecutiveDismissals,
        quietStartDay: clearQuiet ? null : (quietStartDay ?? this.quietStartDay),
        lastNotificationDay: lastNotificationDay ?? this.lastNotificationDay,
        pendingNotifFeature: clearPendingNotif ? null : (pendingNotifFeature ?? this.pendingNotifFeature),
        pendingNotifDay: clearPendingNotif ? null : (pendingNotifDay ?? this.pendingNotifDay),
        pendingNotifAtMs: clearPendingNotif ? null : (pendingNotifAtMs ?? this.pendingNotifAtMs),
        extraPushDays: extraPushDays ?? this.extraPushDays,
        features: features ?? this.features,
      );

  Map<String, Object?> toJson() => {
        if (lastBubbleDay != null) 'last_bubble_day': lastBubbleDay,
        if (consecutiveDismissals != 0) 'consec_dismiss': consecutiveDismissals,
        if (quietStartDay != null) 'quiet_start_day': quietStartDay,
        if (lastNotificationDay != null) 'last_notif_day': lastNotificationDay,
        if (pendingNotifFeature != null) 'pending_notif_feature': pendingNotifFeature,
        if (pendingNotifDay != null) 'pending_notif_day': pendingNotifDay,
        if (pendingNotifAtMs != null) 'pending_notif_ms': pendingNotifAtMs,
        if (extraPushDays.isNotEmpty) 'extra_push_days': extraPushDays.toList()..sort(),
        if (features.isNotEmpty) 'features': {for (final e in features.entries) e.key: e.value.toJson()},
      };

  static _DiscoveryState fromJson(Map<String, dynamic> j) {
    final rawFeatures = j['features'];
    final parsedFeatures = <String, _FeatureRecord>{};
    if (rawFeatures is Map) {
      for (final e in rawFeatures.entries) {
        if (e.value is Map<String, dynamic>) {
          parsedFeatures[e.key.toString()] = _FeatureRecord.fromJson(e.value as Map<String, dynamic>);
        } else if (e.value is Map) {
          parsedFeatures[e.key.toString()] = _FeatureRecord.fromJson(Map<String, dynamic>.from(e.value));
        }
      }
    }
    final rawExtra = j['extra_push_days'];
    final extraDays = <String>{
      if (rawExtra is List)
        for (final item in rawExtra)
          if (item is String) item,
    };
    return _DiscoveryState(
      lastBubbleDay: j['last_bubble_day'] as String?,
      consecutiveDismissals: (j['consec_dismiss'] as num?)?.toInt() ?? 0,
      quietStartDay: j['quiet_start_day'] as String?,
      lastNotificationDay: j['last_notif_day'] as String?,
      pendingNotifFeature: j['pending_notif_feature'] as String?,
      pendingNotifDay: j['pending_notif_day'] as String?,
      pendingNotifAtMs: (j['pending_notif_ms'] as num?)?.toInt(),
      extraPushDays: extraDays,
      features: parsedFeatures,
    );
  }
}

/// Pure Dart selection, cooldown, and notification scheduling rules shared by bubble and discovery pushes.
class DiscoveryRules {
  DiscoveryRules({
    required this.clock,
    required this.storage,
    Random? random,
  }) : _random = random ?? Random();

  static const bubbleQuietDaysAfterTwoDismissals = 7;
  static const firstDismissCooldownDays = 14;
  static const repeatedDismissCooldownDays = 60;
  static const rediscoveryCooldownDays = 14;
  static const notificationMinGapDays = 7;
  static const maxIgnoredNotificationsPerFeature = 2;
  static const notificationHour = 14; // 2:00 PM local time

  final DiscoveryClock clock;
  final DiscoveryStorage storage;
  final Random _random;

  Future<_DiscoveryState> _load() async {
    final raw = await storage.read();
    if (raw == null || raw.isEmpty) return const _DiscoveryState();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return _DiscoveryState.fromJson(decoded);
      if (decoded is Map) return _DiscoveryState.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {}
    return const _DiscoveryState();
  }

  Future<void> _save(_DiscoveryState state) => storage.write(jsonEncode(state.toJson()));

  bool _dismissCooldownActive(_FeatureRecord rec, DateTime today) {
    if (rec.lastDismissedDate == null || rec.dismissCount <= 0) return false;
    final waitDays = rec.dismissCount >= 2 ? repeatedDismissCooldownDays : firstDismissCooldownDays;
    return _dayDiff(today, _parseDayKey(rec.lastDismissedDate!)) < waitDays;
  }

  bool _eligibleForBubble(String feature, _DiscoveryState state, DateTime today, DiscoveryContext ctx) {
    if (ctx.notifiedToday.contains(feature)) return false;
    final rec = state.features[feature] ?? const _FeatureRecord();
    if (_dismissCooldownActive(rec, today)) return false;
    final todayKey = discoveryDayKey(today);
    if (state.pendingNotifFeature == feature && state.pendingNotifDay == todayKey) {
      return false;
    }
    return true;
  }

  String _pickLeastRecentlyShown(List<String> candidates, _DiscoveryState state) {
    int? oldestMs;
    final neverShown = <String>[];
    for (final f in candidates) {
      final shownMs = state.features[f]?.lastShownAtMs;
      if (shownMs == null) {
        neverShown.add(f);
      } else if (oldestMs == null || shownMs < oldestMs) {
        oldestMs = shownMs;
      }
    }
    final tied = neverShown.isNotEmpty
        ? neverShown
        : [
            for (final f in candidates)
              if (state.features[f]?.lastShownAtMs == oldestMs) f,
          ];
    return tied.length == 1 ? tied.first : tied[_random.nextInt(tied.length)];
  }

  /// Picks the highest-priority feature bubble allowed right now, or null if suppressed by frequency/cooldown limits.
  Future<DiscoveryBubblePick?> pickBubble(DiscoveryContext ctx) async {
    final state = await _load();
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = discoveryDayKey(today);

    if (state.lastBubbleDay == todayKey) return null;
    if (state.quietStartDay != null && _dayDiff(today, _parseDayKey(state.quietStartDay!)) < bubbleQuietDaysAfterTwoDismissals) {
      return null;
    }

    // Group 1: time-bound only when true.
    final g1 = <String>[
      if (ctx.fastInDays != null && ctx.fastInDays! >= 0 && ctx.fastInDays! <= 2) DiscoveryFeature.fasts,
      if (ctx.hasNewLifePeriod) DiscoveryFeature.dasha,
      if (ctx.festivalInDays != null && ctx.festivalInDays! >= 0 && ctx.festivalInDays! <= 2) DiscoveryFeature.festival,
    ].where((f) {
      if (!_eligibleForBubble(f, state, today, ctx)) return false;
      final rec = state.features[f];
      return rec?.lastOpenedDate != todayKey;
    }).toList();

    if (g1.isNotEmpty) {
      final picked = _pickLeastRecentlyShown(g1, state);
      return DiscoveryBubblePick(
        feature: picked,
        group: 1,
        needsPremium: !ctx.isPremium && DiscoveryFeature.premiumFeatures.contains(picked),
        context: ctx,
      );
    }

    // Group 2: never opened high-value features.
    final g2 = [
      for (final f in DiscoveryFeature.group2)
        if (!(state.features[f]?.everOpened ?? false) && _eligibleForBubble(f, state, today, ctx)) f,
    ];
    if (g2.isNotEmpty) {
      final picked = _pickLeastRecentlyShown(g2, state);
      return DiscoveryBubblePick(
        feature: picked,
        group: 2,
        needsPremium: !ctx.isPremium && DiscoveryFeature.premiumFeatures.contains(picked),
        context: ctx,
      );
    }

    // Group 3: never opened remaining discovery features.
    final g3 = [
      for (final f in DiscoveryFeature.group3)
        if (!(state.features[f]?.everOpened ?? false) && _eligibleForBubble(f, state, today, ctx)) f,
    ];
    if (g3.isNotEmpty) {
      final picked = _pickLeastRecentlyShown(g3, state);
      return DiscoveryBubblePick(
        feature: picked,
        group: 3,
        needsPremium: !ctx.isPremium && DiscoveryFeature.premiumFeatures.contains(picked),
        context: ctx,
      );
    }

    // Group 4: opened before, not for at least 14 days.
    final g4 = <String>[];
    for (final f in DiscoveryFeature.allRediscoverable) {
      final rec = state.features[f];
      if (rec == null || !rec.everOpened || rec.lastOpenedDate == null) continue;
      if (_dayDiff(today, _parseDayKey(rec.lastOpenedDate!)) < rediscoveryCooldownDays) continue;
      if (!_eligibleForBubble(f, state, today, ctx)) continue;
      g4.add(f);
    }
    if (g4.isNotEmpty) {
      final picked = _pickLeastRecentlyShown(g4, state);
      return DiscoveryBubblePick(
        feature: picked,
        group: 4,
        needsPremium: !ctx.isPremium && DiscoveryFeature.premiumFeatures.contains(picked),
        context: ctx,
      );
    }

    return null;
  }

  /// Records that a bubble was shown for [feature] right now.
  Future<void> markBubbleShown(String feature) async {
    final state = await _load();
    final now = clock();
    final dayKey = discoveryDayKey(now);
    final updated = Map<String, _FeatureRecord>.from(state.features);
    final rec = updated[feature] ?? const _FeatureRecord();
    updated[feature] = rec.copyWith(
      lastShownAtMs: now.millisecondsSinceEpoch,
      lastShownDate: dayKey,
    );
    await _save(state.copyWith(lastBubbleDay: dayKey, features: updated));
  }

  /// Records a dismissal ("Not now") for [feature].
  Future<void> markBubbleDismissed(String feature) async {
    final state = await _load();
    final today = clock();
    final dayKey = discoveryDayKey(today);
    final updated = Map<String, _FeatureRecord>.from(state.features);
    final rec = updated[feature] ?? const _FeatureRecord();
    updated[feature] = rec.copyWith(
      lastDismissedDate: dayKey,
      dismissCount: rec.dismissCount + 1,
    );
    final nextConsecutive = state.consecutiveDismissals + 1;
    if (nextConsecutive >= 2) {
      await _save(state.copyWith(
        consecutiveDismissals: 0,
        quietStartDay: dayKey,
        features: updated,
      ));
    } else {
      await _save(state.copyWith(
        consecutiveDismissals: nextConsecutive,
        features: updated,
      ));
    }
  }

  /// Marks [feature] opened via tapping "Show me" on a bubble. Resets the consecutive dismissal streak.
  Future<bool> markBubbleOpened(String feature) async {
    final state = await _load();
    await _save(state.copyWith(consecutiveDismissals: 0, clearQuiet: true));
    return markOpened(feature);
  }

  /// Marks [feature] opened via any entry point and clears any pending notification for it.
  Future<bool> markOpened(String feature) async {
    final normalized = feature == 'calendar' ? DiscoveryFeature.festival : feature;
    final state = await _load();
    final now = clock();
    final dayKey = discoveryDayKey(now);
    final updated = Map<String, _FeatureRecord>.from(state.features);
    final rec = updated[normalized] ?? const _FeatureRecord();
    updated[normalized] = rec.copyWith(
      lastOpenedAtMs: now.millisecondsSinceEpoch,
      lastOpenedDate: dayKey,
      clearDismiss: true,
      dismissCount: 0,
    );
    final cancelledPending = state.pendingNotifFeature == normalized;
    await _save(state.copyWith(
      clearPendingNotif: cancelledPending,
      features: updated,
    ));
    return cancelledPending;
  }

  /// Records a day when an extra server push arrived on the phone. Returns true if a pending discovery notification on that day was cancelled.
  Future<bool> recordExtraPushDay([DateTime? when]) async {
    final state = await _load();
    final target = when ?? clock();
    final dayKey = discoveryDayKey(target);
    final today = DateTime(target.year, target.month, target.day);
    final pruned = {
      for (final d in state.extraPushDays)
        if (_dayDiff(today, _parseDayKey(d)) <= 14) d,
      dayKey,
    };
    final cancelToday = state.pendingNotifDay == dayKey;
    await _save(state.copyWith(
      extraPushDays: pruned,
      clearPendingNotif: cancelToday,
    ));
    return cancelToday;
  }

  /// Reconciles any past pending notification and returns the next local notification plan (or cancellation).
  Future<DiscoveryNotificationSync> syncAndPlanNotification({required bool allowed}) async {
    var state = await _load();
    final now = clock();
    final today = DateTime(now.year, now.month, now.day);
    var cancelExisting = false;
    var dirty = false;

    // 1. Reconcile any existing pending notification.
    if (state.pendingNotifFeature != null && state.pendingNotifAtMs != null && state.pendingNotifDay != null) {
      final f = state.pendingNotifFeature!;
      final scheduledAt = DateTime.fromMillisecondsSinceEpoch(state.pendingNotifAtMs!);
      final rec = state.features[f] ?? const _FeatureRecord();
      if (!scheduledAt.isAfter(now)) {
        // The scheduled fire time already passed; if it wasn't opened after firing, count it as ignored.
        final updated = Map<String, _FeatureRecord>.from(state.features);
        final openedAfterSchedule = rec.lastOpenedAtMs != null && rec.lastOpenedAtMs! >= state.pendingNotifAtMs!;
        if (!openedAfterSchedule) {
          updated[f] = rec.copyWith(notifIgnoredCount: rec.notifIgnoredCount + 1);
        }
        state = state.copyWith(
          lastNotificationDay: state.pendingNotifDay,
          clearPendingNotif: true,
          features: updated,
        );
        dirty = true;
      } else {
        // Still scheduled in the future: invalidate if disabled, opened, ignored out, same-day bubble, or extra push today.
        final invalid = !allowed ||
            rec.everOpened ||
            rec.notifIgnoredCount >= maxIgnoredNotificationsPerFeature ||
            state.extraPushDays.contains(state.pendingNotifDay) ||
            rec.lastShownDate == state.pendingNotifDay;
        if (!invalid) {
          return DiscoveryNotificationSync(
            cancelExisting: false,
            plan: DiscoveryNotificationPlan(feature: f, scheduledAt: scheduledAt),
          );
        }
        state = state.copyWith(clearPendingNotif: true);
        cancelExisting = true;
        dirty = true;
      }
    }

    if (!allowed) {
      if (dirty) await _save(state);
      return DiscoveryNotificationSync(cancelExisting: cancelExisting);
    }

    // 2. Pick earliest valid day: today if before daytime slot, else tomorrow, respecting 1/week and no extra push day.
    var candidateDay = now.hour < notificationHour ? today : _addDays(today, 1);
    if (state.lastNotificationDay != null) {
      final minWeekDay = _addDays(_parseDayKey(state.lastNotificationDay!), notificationMinGapDays);
      if (candidateDay.isBefore(minWeekDay)) {
        candidateDay = minWeekDay;
      }
    }
    while (state.extraPushDays.contains(discoveryDayKey(candidateDay))) {
      candidateDay = _addDays(candidateDay, 1);
    }

    // 3. Pick a never-opened eligible feature with < 2 ignores, not shown in a bubble on the same day.
    List<String> eligibleForDay(DateTime day) {
      final key = discoveryDayKey(day);
      return [
        for (final f in DiscoveryFeature.notificationEligible)
          if (() {
            final rec = state.features[f] ?? const _FeatureRecord();
            if (rec.everOpened) return false;
            if (rec.notifIgnoredCount >= maxIgnoredNotificationsPerFeature) return false;
            if (rec.lastShownDate == key) return false;
            return true;
          }())
            f,
      ];
    }

    var pool = eligibleForDay(candidateDay);
    if (pool.isEmpty) {
      // Only a same-day bubble could temporarily empty the pool while never-opened items remain; try next day.
      final nextDay = _addDays(candidateDay, 1);
      final retryPool = eligibleForDay(nextDay);
      if (retryPool.isNotEmpty) {
        candidateDay = nextDay;
        while (state.extraPushDays.contains(discoveryDayKey(candidateDay))) {
          candidateDay = _addDays(candidateDay, 1);
        }
        pool = retryPool;
      }
    }
    if (pool.isEmpty) {
      if (dirty) await _save(state);
      return DiscoveryNotificationSync(cancelExisting: cancelExisting);
    }

    final chosen = _pickLeastRecentlyShown(pool, state);
    final scheduledAt = DateTime(candidateDay.year, candidateDay.month, candidateDay.day, notificationHour, 0);
    state = state.copyWith(
      pendingNotifFeature: chosen,
      pendingNotifDay: discoveryDayKey(candidateDay),
      pendingNotifAtMs: scheduledAt.millisecondsSinceEpoch,
    );
    await _save(state);
    return DiscoveryNotificationSync(
      cancelExisting: cancelExisting,
      plan: DiscoveryNotificationPlan(feature: chosen, scheduledAt: scheduledAt),
    );
  }
}
