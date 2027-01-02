import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/kundli.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../auth/birth_city_page.dart';
import '../auth/birth_details_page.dart';
import '../auth/setup_screen.dart' show BirthTimePage;
import '../calendar/calendar_page.dart';
import '../calendar/date_check_page.dart';
import '../calendar/fasts_page.dart';
import '../calendar/muhurta_page.dart';
import '../calendar/week_page.dart';
import '../chart/dasha_page.dart';
import '../chart/love_page.dart';
import '../chart/match_page.dart';
import '../chart/yogas_page.dart';
import '../feature_open.dart';
import '../sky/sky_page.dart';
import '../sky/solar_page.dart';
import '../today/window_clock.dart' show nowProvider;
import '../worship/worship_page.dart';

/// Opens a discovered feature from Explore, Dhruv bubble, or a discovery/server notification,
/// checking sign-in, consent, birth profile, and birth time safely before navigating.
Future<void> openDiscoveredFeature(
  BuildContext context,
  WidgetRef ref,
  String feature, {
  required String source,
  void Function(int tab)? selectTab,
  VoidCallback? onReached, // called when the feature itself is about to show (not a sign-in or birth details step)
}) async {
  final auth = ref.read(authProvider);
  final settings = ref.read(settingsProvider);
  final s = settings.s;
  final lang = settings.lang;
  final nav = Navigator.of(context);
  final publicAllowed = const {
    DiscoveryFeature.solar,
    DiscoveryFeature.sky,
    DiscoveryFeature.worship,
    DiscoveryFeature.sounds,
    DiscoveryFeature.dhruvVoice,
    DiscoveryFeature.dhruvPhoto,
  }.contains(feature);

  if (!publicAllowed && (!auth.signedIn || auth.user?.consented != true)) {
    ref.read(toasterProvider).info(s.signInNeeded);
    return;
  }

  if (feature == DiscoveryFeature.match ||
      feature == DiscoveryFeature.yogas ||
      feature == DiscoveryFeature.dasha ||
      feature == 'love') {
    var profiles = ref.read(profilesProvider).value;
    if (profiles == null) {
      try {
        profiles = await ref.read(profilesProvider.future);
      } catch (_) {}
    }
    if (!context.mounted) return;
    final me = profiles == null ? null : primaryProfile(profiles);
    if (me == null) {
      await nav.push(MaterialPageRoute<void>(builder: (_) => const BirthDetailsPage()));
      return;
    }
    if (!me.timeKnown) {
      await nav.push(MaterialPageRoute<void>(builder: (_) => BirthTimePage(profileId: me.id)));
      return;
    }
    if (me.placeApproximate) {
      await nav.push(MaterialPageRoute<void>(builder: (_) => BirthCityPage(profile: me)));
      return;
    }
    if (feature == 'love') {
      onReached?.call();
      await openFeature(context, 'love', (_) => const LovePage(), source: source);
      return;
    }
    if (feature == DiscoveryFeature.match) {
      onReached?.call();
      await openFeature(context, 'match', (_) => const MatchPage(), source: source);
      return;
    }
    Kundli? kundli = ref.read(kundliProvider(me.id)).value;
    if (kundli == null) {
      try {
        kundli = await ref.read(kundliProvider(me.id).future);
      } catch (_) {}
    }
    if (!context.mounted) return;
    if (kundli == null) {
      ref.read(toasterProvider).info(s.loadError);
      return;
    }
    onReached?.call();
    if (feature == DiscoveryFeature.yogas) {
      await openFeature(
        context,
        'yogas',
        (_) => YogasPage(kundli: kundli!, lang: lang, s: s),
        source: source,
      );
      return;
    }
    final maha = kundli.dasha.mahadasha;
    if (maha == null) {
      recordFeatureOpen(context, 'dasha', source: source);
      if (selectTab != null) {
        selectTab(1);
      } else {
        ref.read(pendingActionProvider.notifier).set('chart');
      }
      return;
    }
    await openFeature(
      context,
      'dasha',
      (_) => DashaPeriodPage(period: maha, lang: lang, s: s),
      source: source,
    );
    return;
  }

  onReached?.call();
  switch (feature) {
    case DiscoveryFeature.fasts:
      await openFeature(context, 'fasts', (_) => const FastsPage(), source: source);
    case DiscoveryFeature.week:
      final now = ref.read(nowProvider)();
      await openFeature(
        context,
        'week',
        (_) => WeekPage(start: WeekPage.startFor(now)),
        source: source,
      );
    case DiscoveryFeature.muhurta:
      await openFeature(context, 'muhurta', (_) => const MuhurtaPage(), source: source);
    case DiscoveryFeature.dateCheck:
      await openFeature(context, 'date_check', (_) => const DateCheckPage(), source: source);
    case DiscoveryFeature.festival:
    case 'calendar':
      await openFeature(context, 'festival', (_) => const CalendarPage(), source: source);
    case DiscoveryFeature.solar:
      await openFeature(context, 'solar', (_) => SolarPage(source: source), source: source);
    case DiscoveryFeature.sky:
      await openFeature(context, 'sky', (_) => const SkyPage(), source: source);
    case DiscoveryFeature.worship:
      await openFeature(context, 'worship', (_) => const WorshipPage(), source: source);
    case DiscoveryFeature.sounds:
      recordFeatureOpen(context, 'sounds', source: source);
      if (selectTab != null) {
        selectTab(3);
      } else {
        ref.read(pendingActionProvider.notifier).set('sounds');
      }
    case DiscoveryFeature.dhruvVoice:
    case DiscoveryFeature.dhruvPhoto:
      recordFeatureOpen(context, feature, source: source);
      if (selectTab != null) {
        selectTab(2);
      } else {
        ref.read(pendingActionProvider.notifier).set('dhruv');
      }
  }
}
