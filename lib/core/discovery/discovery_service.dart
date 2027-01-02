import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/today/window_clock.dart' show nowProvider;
import '../analytics/analytics.dart';
import '../api/fasts.dart';
import '../i18n/strings.dart';
import '../reminders/local_reminders.dart';
import '../state/auth.dart';
import '../state/billing.dart';
import '../state/chart.dart';
import '../state/notify_plan.dart';
import '../state/providers.dart';
import 'discovery_rules.dart';

const discoveryNotificationId = 9500001;
const discoveryPayloadPrefix = 'discovery:';

class PrefsDiscoveryStorage implements DiscoveryStorage {
  PrefsDiscoveryStorage(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'discovery_v1';

  @override
  Future<String?> read() async => _prefs.getString(_key);

  @override
  Future<void> write(String value) => _prefs.setString(_key, value);
}

final discoveryClockProvider = Provider<DiscoveryClock>((ref) => ref.watch(nowProvider));
final discoveryRandomProvider = Provider<Random>((ref) => Random());

/// Upcoming fasts fetched silently for Explore and discovery; fails softly to null so UI never shows an error or spinner.
final discoveryFastsProvider = FutureProvider.autoDispose<FastsSchedule?>((ref) async {
  final auth = ref.watch(authProvider);
  if (!auth.signedIn || auth.user?.consented != true) return null;
  ref.watch(settingsProvider.select((s) => s.homePlace?.id));
  try {
    return await ref.watch(apiClientProvider).fasts();
  } catch (_) {
    return null;
  }
});

class DiscoveryState {
  const DiscoveryState({
    this.activeBubble,
  });

  final DiscoveryBubblePick? activeBubble;

  DiscoveryState copyWith({
    DiscoveryBubblePick? activeBubble,
    bool clearBubble = false,
  }) =>
      DiscoveryState(
        activeBubble: clearBubble ? null : (activeBubble ?? this.activeBubble),
      );
}

String formatDiscoveryDate(DateTime d, String lang) {
  try {
    return DateFormat('d MMMM', lang == 'hi' ? 'hi' : 'en').format(d);
  } catch (_) {
    return '${d.day}/${d.month}';
  }
}

class DiscoveryController extends Notifier<DiscoveryState> {
  bool _shownLoggedForCurrentBubble = false;
  Future<void> _opQueue = Future.value();
  String? _lastScheduledSignature;

  @override
  DiscoveryState build() => const DiscoveryState();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _opQueue.then((_) => action());
    _opQueue = next.then((_) {}, onError: (_, _) {});
    return next;
  }

  DiscoveryRules _rules() => DiscoveryRules(
        clock: ref.read(discoveryClockProvider),
        storage: PrefsDiscoveryStorage(ref.read(sharedPreferencesProvider)),
        random: ref.read(discoveryRandomProvider),
      );

  DiscoveryContext _buildContext() {
    final now = ref.read(discoveryClockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final lang = ref.read(settingsProvider).lang;
    final isPremium = ref.read(isPremiumProvider) == true;

    // 1. Next fast within 2 days.
    int? fastInDays;
    String? fastName;
    String? fastDateLabel;
    final fasts = ref.read(discoveryFastsProvider).value;
    if (fasts != null) {
      FastDay? soonest;
      for (final f in fasts.fasts) {
        final d = DateTime(f.date.year, f.date.month, f.date.day);
        if (d.isBefore(today)) continue;
        if (soonest == null || d.isBefore(soonest.date)) soonest = f;
      }
      if (soonest != null) {
        final diff = DateTime.utc(soonest.date.year, soonest.date.month, soonest.date.day)
            .difference(DateTime.utc(today.year, today.month, today.day))
            .inDays;
        if (diff >= 0 && diff <= 2) {
          fastInDays = diff;
          fastName = soonest.name.of(lang);
          fastDateLabel = formatDiscoveryDate(soonest.date, lang);
        }
      }
    }

    // 2. Festival within 2 days (only checked if calendar month is already loaded or cached).
    int? festivalInDays;
    String? festivalName;
    String? festivalDateLabel;
    final months = {
      (today.year, today.month),
      (today.add(const Duration(days: 2)).year, today.add(const Duration(days: 2)).month),
    };
    for (final m in months) {
      final cal = ref.read(calendarProvider(m)).value;
      if (cal == null) continue;
      for (final day in cal.days) {
        if (day.festivals.isEmpty) continue;
        final diff = DateTime.utc(day.date.year, day.date.month, day.date.day)
            .difference(DateTime.utc(today.year, today.month, today.day))
            .inDays;
        if (diff >= 0 && diff <= 2 && (festivalInDays == null || diff < festivalInDays)) {
          festivalInDays = diff;
          festivalName = day.festivals.first.of(lang);
          festivalDateLabel = formatDiscoveryDate(day.date, lang);
        }
      }
    }

    // 3. New life period (maha or antar dasha starting around today).
    bool hasNewLifePeriod = false;
    String? lifePeriodPlanet;
    final profiles = ref.read(profilesProvider).value ?? const [];
    final me = primaryProfile(profiles);
    if (me != null && me.exact) {
      final kundli = ref.read(kundliProvider(me.id)).value;
      if (kundli != null) {
        for (final p in [kundli.dasha.mahadasha, kundli.dasha.antardasha]) {
          if (p == null) continue;
          final diff = p.start
              .difference(DateTime.utc(today.year, today.month, today.day))
              .inDays;
          if (diff >= -1 && diff <= 2) {
            hasNewLifePeriod = true;
            lifePeriodPlanet = p.lord.of(lang);
            break;
          }
        }
      }
    }

    // What was notified today is not offered again by the bubble. The plan's "ask" is Dhruv's two features here.
    final notified = ref.read(notifyPlanProvider)?.notifiedToday ?? const <String>{};

    return DiscoveryContext(
      notifiedToday: {
        ...notified,
        if (notified.contains('ask')) ...[DiscoveryFeature.dhruvVoice, DiscoveryFeature.dhruvPhoto],
      },
      isPremium: isPremium,
      fastInDays: fastInDays,
      fastName: fastName,
      fastDateLabel: fastDateLabel,
      hasNewLifePeriod: hasNewLifePeriod,
      lifePeriodPlanet: lifePeriodPlanet,
      festivalInDays: festivalInDays,
      festivalName: festivalName,
      festivalDateLabel: festivalDateLabel,
    );
  }

  /// Evaluates whether a Dhruv bubble should appear right now and sets [DiscoveryState.activeBubble].
  Future<void> considerBubble() => _enqueue(() async {
        final auth = ref.read(authProvider);
        if (!auth.signedIn || auth.user?.consented != true) return;
        if (state.activeBubble != null) return;
        final pick = await _rules().pickBubble(_buildContext());
        if (pick == null) return;
        _shownLoggedForCurrentBubble = false;
        state = state.copyWith(activeBubble: pick);
      });

  /// Records the bubble impression once it is actually visible on Today.
  Future<void> markBubbleDisplayed(DiscoveryBubblePick pick) => _enqueue(() async {
        if (_shownLoggedForCurrentBubble && state.activeBubble?.feature == pick.feature) return;
        _shownLoggedForCurrentBubble = true;
        await _rules().markBubbleShown(pick.feature);
        ref.read(analyticsProvider).event(AnalyticsEvent.dhruvBubbleShown, {
          'feature': pick.feature,
          'group': '${pick.group}',
        });
      }).then((_) => syncNotifications());

  /// Dismisses the active bubble ("Not now"), persists cooldowns, and logs analytics.
  Future<void> dismissBubble() => _enqueue(() async {
        final pick = state.activeBubble;
        if (pick == null) return;
        _shownLoggedForCurrentBubble = false;
        state = state.copyWith(clearBubble: true);
        await _rules().markBubbleDismissed(pick.feature);
        ref.read(analyticsProvider).event(AnalyticsEvent.dhruvBubbleDismissed, {
          'feature': pick.feature,
          'group': '${pick.group}',
        });
      });

  /// Consumes the active bubble when tapped ("Show me") so the caller opens the feature with source 'bubble'.
  Future<DiscoveryBubblePick?> acceptBubble() => _enqueue(() async {
        final pick = state.activeBubble;
        if (pick == null) return null;
        _shownLoggedForCurrentBubble = false;
        state = state.copyWith(clearBubble: true);
        final cancelledPending = await _rules().markBubbleOpened(pick.feature);
        if (cancelledPending) {
          _lastScheduledSignature = null;
          try {
            await ref.read(localRemindersProvider).cancel(discoveryNotificationId);
          } catch (_) {}
        }
        return pick;
      }).then((pick) {
        if (pick != null) unawaited(syncNotifications());
        return pick;
      });

  void hideBubbleTransiently() {
    if (state.activeBubble != null) {
      _shownLoggedForCurrentBubble = false;
      state = state.copyWith(clearBubble: true);
    }
  }

  /// Marks [feature] opened via any entry point and cancels/resyncs any pending discovery notification.
  Future<void> markOpened(String feature) => _enqueue(() async {
        ref.read(notifyPlanProvider.notifier).featureOpened(feature);
        final cancelledPending = await _rules().markOpened(feature);
        if (cancelledPending) {
          _lastScheduledSignature = null;
          try {
            await ref.read(localRemindersProvider).cancel(discoveryNotificationId);
          } catch (_) {}
        }
        return cancelledPending;
      }).then((cancelledPending) {
        if (cancelledPending) unawaited(syncNotifications());
      });

  /// Records a day when an extra server push arrived on the phone and reschedules away from today if needed.
  Future<void> recordExtraPush([DateTime? when]) => _enqueue(() async {
        final cancelToday = await _rules().recordExtraPushDay(when);
        if (cancelToday) {
          _lastScheduledSignature = null;
          try {
            await ref.read(localRemindersProvider).cancel(discoveryNotificationId);
          } catch (_) {}
        }
      }).then((_) => syncNotifications());

  /// Keeps the single weekly local discovery notification aligned with rules, switches, and OS permission.
  Future<void> syncNotifications() => _enqueue(() async {
        final auth = ref.read(authProvider);
        if (!auth.signedIn || auth.user?.consented != true) return;
        final reminders = ref.read(localRemindersProvider);
        var tipsOn = ref.read(extraTipsProvider).value;
        if (tipsOn == null) {
          try {
            tipsOn = await ref.read(extraTipsProvider.future);
          } catch (_) {
            tipsOn = false;
          }
        }
        final push = ref.read(pushServiceProvider);
        var permissionAllowed = true;
        if (push != null) {
          try {
            permissionAllowed = await push.notificationsAllowed();
          } catch (_) {
            permissionAllowed = false;
          }
        }
        // With the daily plan on, the server's messages take the place of this phone's weekly one.
        final planOn = ref.read(sharedPreferencesProvider).getBool(notifyPlanOnKey) ?? false;
        final allowed = (tipsOn ?? false) && permissionAllowed && !planOn;
        final sync = await _rules().syncAndPlanNotification(allowed: allowed);
        if (sync.cancelExisting || sync.plan == null) {
          _lastScheduledSignature = null;
          try {
            await reminders.cancel(discoveryNotificationId);
          } catch (_) {}
        }
        final plan = sync.plan;
        if (plan == null) return;
        final settings = ref.read(settingsProvider);
        final s = settings.s;
        final signature = '${plan.feature}|${plan.scheduledAt.millisecondsSinceEpoch}|${settings.lang}';
        if (_lastScheduledSignature == signature) return;
        final copy = discoveryNotificationCopy(s, plan.feature);
        try {
          final scheduled = await reminders.schedule(
            id: discoveryNotificationId,
            at: plan.scheduledAt,
            title: copy.title,
            body: copy.body,
            payload: '$discoveryPayloadPrefix${plan.feature}',
            requestPermission: false,
          );
          if (scheduled) _lastScheduledSignature = signature;
        } catch (_) {
          debugPrint('Failed to schedule discovery notification');
        }
      });
}

final discoveryProvider = NotifierProvider<DiscoveryController, DiscoveryState>(
  DiscoveryController.new,
);

({String title, String body, String? premiumNote}) discoveryBubbleCopy(
  Strings s,
  DiscoveryBubblePick pick,
) {
  final ctx = pick.context;
  final premiumNote = pick.needsPremium ? s.bubblePremiumNote : null;
  return switch (pick.feature) {
    DiscoveryFeature.fasts => (
        title: (ctx.fastName != null && ctx.fastDateLabel != null)
            ? s.bubbleOnDate(ctx.fastName!, ctx.fastDateLabel!)
            : s.exploreFastFallbackTitle,
        body: s.bubbleFastSoonSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.dasha => (
        title: ctx.lifePeriodPlanet != null
            ? s.bubbleDashaTitle(ctx.lifePeriodPlanet!)
            : s.bubbleDashaGenericTitle,
        body: ctx.lifePeriodPlanet != null ? s.bubbleDashaSub : s.bubbleDashaGenericSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.festival => (
        title: (ctx.festivalName != null && ctx.festivalDateLabel != null)
            ? s.bubbleOnDate(ctx.festivalName!, ctx.festivalDateLabel!)
            : s.festivals,
        body: s.bubbleFestivalSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.solar => (
        title: s.bubbleSolarTitle,
        body: s.bubbleSolarSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.match => (
        title: s.bubbleMatchTitle,
        body: s.bubbleMatchSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.week => (
        title: s.bubbleWeekTitle,
        body: s.bubbleWeekSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.muhurta => (
        title: s.bubbleMuhurtaTitle,
        body: s.bubbleMuhurtaSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.dateCheck => (
        title: s.bubbleDateCheckTitle,
        body: s.bubbleDateCheckSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.yogas => (
        title: s.bubbleYogasTitle,
        body: s.bubbleYogasSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.sky => (
        title: s.bubbleSkyTitle,
        body: s.bubbleSkySub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.worship => (
        title: s.bubbleWorshipTitle,
        body: s.bubbleWorshipSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.sounds => (
        title: s.bubbleSoundsTitle,
        body: s.bubbleSoundsSub,
        premiumNote: premiumNote,
      ),
    DiscoveryFeature.dhruvVoice => (
        title: s.bubbleVoiceTitle,
        body: s.bubbleVoiceSub,
        premiumNote: premiumNote,
      ),
    _ => (
        title: s.bubblePhotoTitle,
        body: s.bubblePhotoSub,
        premiumNote: premiumNote,
      ),
  };
}

({String title, String body}) discoveryNotificationCopy(Strings s, String feature) =>
    switch (feature) {
      DiscoveryFeature.match => (title: s.notifMatchTitle, body: s.notifMatchBody),
      DiscoveryFeature.muhurta => (title: s.notifMuhurtaTitle, body: s.notifMuhurtaBody),
      DiscoveryFeature.dateCheck => (title: s.notifDateCheckTitle, body: s.notifDateCheckBody),
      DiscoveryFeature.yogas => (title: s.notifYogasTitle, body: s.notifYogasBody),
      _ => (title: s.notifSolarTitle, body: s.notifSolarBody),
    };
