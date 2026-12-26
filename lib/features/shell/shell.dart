import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/api/chat.dart';
import '../../core/notifications/quick_ask.dart';
import '../../core/push/dhruv_push.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/toast.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../ask/dhruv_avatar.dart';
import '../ask/open_dhruv.dart';
import '../auth/birth_details_page.dart';
import '../chart/chart_screen.dart';
import '../me/me_screen.dart';
import '../sounds/sounds_screen.dart';
import '../premium/paywall_page.dart';
import '../calendar/calendar_page.dart';
import '../calendar/fasts_page.dart';
import '../calendar/week_page.dart';
import '../worship/worship_page.dart';
import '../sky/sky_page.dart';
import '../today/planet_story_page.dart';
import '../today/ask_bar.dart';
import '../today/today_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> with WidgetsBindingObserver {
  static const _tabNames = ['today', 'chart', 'ask', 'sounds', 'me'];
  int _tab = 0;
  MethodChannel? _quickAsk;
  MethodChannel? _dhruvPush;
  DhruvPush? _openedPush;
  AskTopic? _askTopic;
  bool _wasAway = false;
  bool _askOpened = false; // Mount the UI on first visit, after the welcome has had a chance to load.
  Timer? _backTimer;
  bool _backArmed = false;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateTimer = Timer(MomentRules.updateMinUse, () {
      if (mounted) unawaited(_checkForUpdate());
    });
    _quickAsk = ref.read(quickAskChannelProvider);
    _dhruvPush = ref.read(dhruvPushChannelProvider);
    _dhruvPush?.setMethodCallHandler((call) async {
      if (call.method == 'actionAvailable') await _takeDhruvPush();
    });
    _quickAsk?.setMethodCallHandler((call) async {
      if (call.method == 'actionAvailable') await _takeQuickAskAction();
    });
    // Wait for the shell's pending-action listener on a cold start.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(_takeQuickAskAction());
      unawaited(_takeDhruvPush());
      unawaited(_flushQuickAskAnalytics());
      await askForPushOnce(ref, quickAsk: _quickAsk != null && ref.read(quickAskEnabledProvider));
      if (mounted) ref.read(quickAskSyncProvider)?.call();
    });
  }

  @override
  void dispose() {
    _backTimer?.cancel();
    _updateTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _quickAsk?.setMethodCallHandler(null);
    _dhruvPush?.setMethodCallHandler(null);
    super.dispose();
  }

  bool _canOfferUpdate() {
    if (!mounted) return false;
    if (_tab == 2 || _tab == 3) return false; // never in chat or sounds
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return false; // keyboard open: typing
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false; // a pushed page, sheet or dialog is on top
    return true;
  }

  Future<void> _checkForUpdate() async {
    if (!_canOfferUpdate()) return;
    await ref.read(appMomentsProvider.notifier).checkForUpdate(
      canOffer: () => mounted && _canOfferUpdate(),
    );
  }

  void _disarmBack() {
    _backTimer?.cancel();
    _backTimer = null;
    _backArmed = false;
  }

  /// System back on the home shell: other tabs return to Today; Today asks for a second back within two seconds.
  void _handleBack() {
    if (_tab != 0) {
      _disarmBack();
      _goTo(0);
      return;
    }
    if (_backArmed) {
      _disarmBack();
      unawaited(SystemNavigator.pop());
      return;
    }
    _backArmed = true;
    _backTimer?.cancel();
    _backTimer = Timer(const Duration(seconds: 2), _disarmBack);
    final s = ref.read(settingsProvider).s;
    ref.read(toasterProvider).info(
      s.pressBackAgain,
      key: const ValueKey('back-exit-toast'),
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) _wasAway = true;
    if (state != AppLifecycleState.resumed) return;
    ref.invalidate(notificationStatusProvider);
    unawaited(_flushQuickAskAnalytics());
    ref.invalidate(inboxProvider); // messages may have come while it was away
    ref.read(quickAskSyncProvider)?.call(reopen: _wasAway);
    _wasAway = false;
    if (_askOpened) {
      final chat = ref.read(askProvider.notifier);
      chat.expireReplyLimits();
      unawaited(chat.reload());
    }
  }

  Future<void> _takeQuickAskAction() async {
    final action = await _quickAsk?.invokeMethod<String>('takeAction');
    if (!mounted || action == null) return;
    if (action == 'ask') {
      ref.read(analyticsProvider).event(AnalyticsEvent.dhruvMessageOpen, {'type': 'quick_ask'});
    }
    _openFromPush(action, source: 'quick_ask_notification');
  }

  Future<void> _takeDhruvPush() async {
    final channel = _dhruvPush;
    if (channel == null) return;
    final Map<String, dynamic>? data;
    try {
      data = await channel.invokeMapMethod<String, dynamic>('takeAction');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
    if (!mounted || data == null) return;
    final push = parseDhruvPush(data);
    if (push == null) return;
    setState(() => _openedPush = push);
    ref.read(analyticsProvider).event(AnalyticsEvent.dhruvMessageOpen, {'type': push.type});
    _openFromPush('dhruv');
    await ref.read(askProvider.notifier).reload(conversationId: push.conversationId);
  }

  Future<void> _flushQuickAskAnalytics() async {
    final channel = _quickAsk;
    if (channel != null) await flushQuickAskAnalytics(ref, channel);
  }

  /// A tapped notification names a screen (the push's click_action). Unknown names are ignored.
  void _openFromPush(String action, {String? campaign, String? source}) {
    ref.read(analyticsProvider).event(AnalyticsEvent.pushOpen, {
      'action': action,
      'campaign': ?campaign,
    });
    if (action == 'premium') {
      PaywallPage.open(context, source ?? (campaign == null ? 'push' : 'offer_push'));
      return;
    }
    if (action == 'birth') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage()));
      return;
    }
    // The Sky page, or one planet's card for today ("planet:<area>"), over the Today tab.
    if (action == 'sky' || action.startsWith('planet:')) {
      setState(() => _selectTab(0));
      if (action == 'sky') {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkyPage()));
      } else {
        openFeature(context, 'planet_story', (_) => PlanetStoryPage(initialArea: action.substring(7)));
      }
      return;
    }
    if (action == 'worship') {
      setState(() => _selectTab(0));
      openFeature(context, 'worship', (_) => const WorshipPage());
      return;
    }
    if (action == 'week') {
      setState(() => _selectTab(0));
      openFeature(context, 'week', (_) => WeekPage(start: WeekPage.startFor(DateTime.now())));
      return;
    }
    if (action == 'calendar') {
      setState(() => _selectTab(0));
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CalendarPage()));
      return;
    }
    if (action == 'fasts') {
      setState(() => _selectTab(0));
      openFeature(context, 'fasts', (_) => const FastsPage());
      return;
    }
    final i = action == 'dhruv' ? 2 : _tabNames.indexOf(action);
    if (i < 0) return;
    if (i == 2) Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() => _selectTab(i));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dhruvTopicRequestProvider, (_, topic) {
      if (topic == null) return;
      ref.read(dhruvTopicRequestProvider.notifier).set(null);
      Navigator.of(context).popUntil((route) => route.isFirst);
      setState(() {
        _openedPush = null;
        _askTopic = topic;
        _selectTab(2);
      });
    });
    ref.listen(pushTapsProvider, (_, next) => next.whenData((tap) => _openFromPush(tap.action, campaign: tap.campaign)));
    ref.listen(pendingActionProvider, (_, a) {
      if (a == null) return;
      ref.read(pendingActionProvider.notifier).set(null);
      _openFromPush(a, source: 'inbox');
    });
    // A message that arrives while the app is open is shown here (Android does not show those by itself).
    ref.listen(pushForegroundProvider, (_, next) => next.whenData((m) {
          ref.invalidate(inboxProvider);
          if (m.dhruv case final push?) {
            unawaited(ref.read(askProvider.notifier).reload(conversationId: push.conversationId));
            return; // The native service posts the Android notification.
          }
          final a = m.action;
          ref.read(toasterProvider).push(m.title, m.body, openLabel: ref.read(settingsProvider).s.open, onOpen: a == null ? null : () => _openFromPush(a, campaign: m.campaign));
        }));
    ref.listen(profilesProvider.select((profiles) => profiles.value?.firstOrNull?.id), (previous, next) {
      if (next != null && next != previous && ref.read(askProvider).needsBirth) {
        unawaited(ref.read(askProvider.notifier).load());
      }
    });
    final unread = ref.watch(askProvider.select((a) => a.welcomePending));
    final updateReady = ref.watch(appMomentsProvider.select((m) => m.updateReady));
    final s = ref.watch(settingsProvider).s;
    final items = [
      (Icons.auto_awesome_rounded, s.today),
      (Icons.grid_view_rounded, s.chart),
      (Icons.chat_bubble_outline_rounded, s.dhruv),
      (Icons.headphones_rounded, s.sounds),
      (Icons.person_outline_rounded, s.me),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: IndexedStack(index: _tab, children: [const TodayScreen(), const ChartScreen(), if (_askOpened) AskScreen(active: _tab == 2, openedPush: _openedPush, topic: _askTopic, onDismissTopic: () => setState(() => _askTopic = null)) else const SizedBox.shrink(), const SoundsScreen(), const MeScreen()]),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Color(0xF207061A), border: Border(top: BorderSide(color: Night.line))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (updateReady)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Material(
                  color: Night.surfaceRaised,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    key: const ValueKey('update-ready-bar'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => ref.read(appMomentsProvider.notifier).restartForUpdate(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(children: [
                        const Icon(Icons.system_update_alt_rounded, size: 18, color: Night.cyan),
                        const SizedBox(width: 8),
                        Expanded(child: Text(s.updateReadyRestart, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))),
                        const Icon(Icons.restart_alt_rounded, size: 18, color: Night.cyan),
                      ]),
                    ),
                  ),
                ),
              ),
            // A way into the chat on every tab but Ask itself.
            if (_tab != 2) AskBar(hint: switch (_tab) { 1 => s.askChartHint, 3 => s.askSoundsHint, _ => s.askAnything }, onTap: () => _goTo(2)),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Row(children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: _tab == i,
                      label: items[i].$2,
                      child: InkWell(
                        key: ValueKey('tab-$i'),
                        onTap: () => _goTo(i),
                        // Every tab is the same size. The one you are on is brighter and has a small mark under it.
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          if (i == 2)
                            Stack(clipBehavior: Clip.none, children: [
                              const DhruvAvatar(size: 22),
                              if (unread && _tab != 2)
                                const Positioned(
                                  top: 0,
                                  right: -3,
                                  child: DecoratedBox(
                                    key: ValueKey('dhruv-unread'),
                                    decoration: BoxDecoration(color: Night.cyan, shape: BoxShape.circle),
                                    child: SizedBox.square(dimension: 7),
                                  ),
                                ),
                            ])
                          else
                            Icon(items[i].$1, size: 22, color: _tab == i ? Night.text : Night.muted),
                          const SizedBox(height: 2),
                          Text(items[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, height: 1.3, fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500, color: _tab == i ? Night.text : Night.muted)),
                          const SizedBox(height: 4),
                          Container(width: 16, height: 3, decoration: BoxDecoration(gradient: _tab == i ? Night.glow : null, borderRadius: BorderRadius.circular(2))),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    ),
    );
  }

  void _selectTab(int i) {
    _tab = i;
    if (i != 2) {
      _openedPush = null;
      _askTopic = null;
      return;
    }
    _askOpened = true;
    ref.read(askProvider.notifier).activate();
  }

  void _goTo(int i) {
    setState(() {
      _disarmBack();
      _selectTab(i);
    });
    ref.read(analyticsProvider).event(AnalyticsEvent.tabView, {'tab': _tabNames[i]});
    unawaited(_checkForUpdate());
  }
}
