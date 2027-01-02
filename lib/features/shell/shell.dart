import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/analytics/analytics.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/api/chat.dart';
import '../../core/discovery/discovery_rules.dart';
import '../../core/discovery/discovery_service.dart';
import '../../core/notifications/quick_ask.dart';
import '../../core/push/dhruv_push.dart';
import '../../core/push/notify_channels.dart';
import '../../core/state/notify_plan.dart';
import '../../core/reminders/local_reminders.dart';
import '../../core/state/ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/dhruv_frequency.dart';
import '../../core/state/dhruv_seen.dart';
import '../../core/state/followups.dart';
import '../../core/state/phone_country.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/toast.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../ask/dhruv_avatar.dart';
import '../ask/open_dhruv.dart';
import '../auth/birth_details_page.dart';
import '../chart/chart_screen.dart';
import '../discovery/open_discovery_feature.dart';
import '../me/me_screen.dart';
import '../sounds/sounds_screen.dart';
import '../premium/paywall_page.dart';
import '../today/planet_story_page.dart';
import '../today/today_focus.dart';
import '../today/ask_bar.dart';
import '../today/dhruv_bubble.dart';
import '../today/today_screen.dart';
import '../today/window_clock.dart' show nowProvider;
import '../widget_offer/widget_sheet.dart';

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
  Timer? _bubbleTimer;
  Timer? _widgetTimer;
  bool _widgetStep = false; // the launch's other questions are done, so the widget may be offered
  StreamSubscription<String>? _reminderSub;
  String? _recordedInboxExtraDay;
  bool _dhruvVisible = false, _meVisible = false; // the tab is chosen and nothing covers it

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateTimer = Timer(MomentRules.updateMinUse, () {
      if (mounted) unawaited(_checkForUpdate());
    });
    _scheduleBubbleCheck();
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
      final reminders = ref.read(localRemindersProvider);
      unawaited(createNotifyChannels(ref.read(settingsProvider).s));
      unawaited(_refreshPlan());
      _reminderSub = reminders.selectedPayloads.listen(_handleReminderPayload);
      unawaited(_takeQuickAskAction());
      unawaited(_takeDhruvPush());
      unawaited(_flushQuickAskAnalytics());
      final launchPayload = await reminders.takeInitialPayload();
      if (mounted && launchPayload != null) {
        _handleReminderPayload(launchPayload);
      }
      if (!mounted) return;
      final asked = ref.read(sharedPreferencesProvider).getBool('push_prompted') == true;
      await askForPushOnce(ref, quickAsk: _quickAsk != null && ref.read(quickAskEnabledProvider));
      if (mounted) {
        // One question a launch: not straight after the phone's notification question.
        _widgetStep = asked || ref.read(sharedPreferencesProvider).getBool('push_prompted') != true;
        _scheduleWidgetOffer();
        ref.read(quickAskSyncProvider)?.call();
        unawaited(ref.read(discoveryProvider.notifier).syncNotifications());
      }
    });
  }

  @override
  void dispose() {
    _backTimer?.cancel();
    _updateTimer?.cancel();
    _bubbleTimer?.cancel();
    _widgetTimer?.cancel();
    _reminderSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _quickAsk?.setMethodCallHandler(null);
    _dhruvPush?.setMethodCallHandler(null);
    super.dispose();
  }

  /// Loads the daily plan and reports the opening. The weekly phone tip follows whether the plan is on.
  Future<void> _refreshPlan({bool opened = true}) async {
    final before = ref.read(sharedPreferencesProvider).getBool(notifyPlanOnKey) ?? false;
    await ref.read(notifyPlanProvider.notifier).refresh(opened: opened);
    if (!mounted) return;
    if ((ref.read(sharedPreferencesProvider).getBool(notifyPlanOnKey) ?? false) != before) {
      await ref.read(discoveryProvider.notifier).syncNotifications();
    }
  }

  /// Dhruv is in front of the person: he came into view, the app came back to him, or his notification was opened.
  void _dhruvOpened() {
    ref.read(dhruvSeenProvider).opened();
    unawaited(ref.read(followupsProvider.notifier).refresh()); // an offer not answered yet is shown again
  }

  /// Two rows on Me show only when the server has something for them, so they are asked for each time it comes into view.
  void _meOpened() {
    unawaited(ref.read(followupsProvider.notifier).refresh());
    unawaited(ref.read(dhruvFrequencyProvider.notifier).refresh());
  }

  /// Every way of reaching Dhruv ends in his tab being chosen with nothing over it, so it is noticed here, once for all.
  void _noticeVisibleTab(bool isCurrentRoute) {
    final dhruv = isCurrentRoute && _tab == 2, me = isCurrentRoute && _tab == 4;
    final dhruvCame = dhruv && !_dhruvVisible, meCame = me && !_meVisible;
    _dhruvVisible = dhruv;
    _meVisible = me;
    if (!dhruvCame && !meCame) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (dhruvCame) _dhruvOpened();
      if (meCame) _meOpened();
    });
  }

  /// A moment after Today has loaded, and before Dhruv's bubble would come. A slow connection gets a few more looks.
  void _scheduleWidgetOffer([int looks = 10]) {
    _widgetTimer?.cancel();
    if (looks == 0 || !_widgetStep || ref.read(widgetPinnerProvider) == null) return;
    _widgetTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      if (_canOfferWidget()) {
        unawaited(_maybeOfferWidget());
      } else {
        _scheduleWidgetOffer(looks - 1);
      }
    });
  }

  /// Only over a loaded Today with nothing else asking for attention. The widgets draw the person's own day, so only
  /// with their own chart.
  bool _canOfferWidget() {
    if (!mounted || _tab != 0 || !_canOfferUpdate()) return false;
    if (WidgetsBinding.instance.lifecycleState case final state? when state != AppLifecycleState.resumed) return false;
    if (ref.read(appMomentsProvider.notifier).busy) return false;
    if (ref.read(discoveryProvider).activeBubble != null) return false;
    if (ref.read(todayModeProvider) != TodayMode.personal || ref.read(needsCityProvider)) return false;
    // As Today does: no card is asked for while the city may still have to be asked first.
    if (ref.read(settingsProvider).homePlace == null && !ref.read(phoneCountryProvider).hasValue) return false;
    return ref.read(dayOffsetProvider) == 0 && ref.read(cardProvider).value != null;
  }

  Future<void> _maybeOfferWidget() async {
    final pinner = ref.read(widgetPinnerProvider);
    if (pinner == null || !_canOfferWidget()) return;
    final rules = ref.read(momentRulesProvider);
    final placed = await pinner.placed();
    if (placed == null) return;
    if (placed.isNotEmpty) return rules.markWidgetPlaced();
    if (!await rules.canOfferWidget()) return;
    // An earlier "Add" that came to nothing may have been the last chance.
    if (await rules.settleWidgetAdd() && !await rules.canOfferWidget()) return;
    if (!_canOfferWidget()) return;
    _widgetStep = false; // once a launch
    await rules.markWidgetOffered();
    if (!mounted) return;
    if (!await showWidgetSheet(context, source: 'auto')) await rules.markWidgetRefused();
  }

  void _scheduleBubbleCheck() {
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(seconds: 3), _maybeShowBubble);
  }

  bool _canShowBubble() {
    if (!mounted || _tab != 0) return false;
    if (ref.read(appMomentsProvider).updateReady) return false;
    final mode = ref.read(todayModeProvider);
    if (mode != TodayMode.personal && mode != TodayMode.rashi) return false;
    if (ref.read(needsCityProvider)) return false;
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return false;
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) return false;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return false;
    return true;
  }

  Future<void> _maybeShowBubble() async {
    if (!_canShowBubble()) return;
    final notifier = ref.read(discoveryProvider.notifier);
    await notifier.considerBubble();
    if (!mounted) return;
    if (!_canShowBubble()) {
      notifier.hideBubbleTransiently();
      return;
    }
    final pick = ref.read(discoveryProvider).activeBubble;
    if (pick != null) {
      await notifier.markBubbleDisplayed(pick);
    }
  }

  void _handleReminderPayload(String payload) {
    if (!mounted || !payload.startsWith(discoveryPayloadPrefix)) return;
    final feature = payload.substring(discoveryPayloadPrefix.length);
    setState(() => _selectTab(0));
    unawaited(openDiscoveredFeature(
      context,
      ref,
      feature,
      source: 'notification',
      selectTab: (tab) => setState(() {
        _disarmBack();
        _selectTab(tab);
      }),
    ));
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
    unawaited(ref.read(discoveryProvider.notifier).syncNotifications());
    unawaited(_refreshPlan(opened: _wasAway));
    _wasAway = false;
    if (_dhruvVisible) _dhruvOpened();
    if (_meVisible) _meOpened();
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
    final chat = ref.read(askProvider.notifier);
    if (ref.read(askProvider).loadFailed) unawaited(chat.load());
    await chat.reload(conversationId: push.conversationId);
  }

  Future<void> _flushQuickAskAnalytics() async {
    final channel = _quickAsk;
    if (channel != null) await flushQuickAskAnalytics(ref, channel);
  }

  /// A tapped notification names a screen (the push's click_action). Unknown names are ignored.
  void _openFromPush(String action, {String? campaign, String? source, String? nid, String? text}) {
    ref.read(analyticsProvider).event(AnalyticsEvent.pushOpen, {
      'action': action,
      'campaign': ?campaign,
      'text': ?text,
    });
    // The daily plan records which of its messages were tapped, and whether the tap reached its screen.
    final id = int.tryParse(nid ?? '');
    final plan = ref.read(notifyPlanProvider.notifier);
    if (id != null) plan.tapped(id, opened: false);
    void reached() {
      if (id != null) plan.tapped(id, opened: true);
    }
    ref.read(todayFocusProvider.notifier).set(null);
    // Today, tomorrow, or one part of Today ("today:<part>").
    if (action == 'today' || action == 'tomorrow' || action.startsWith('today:')) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      ref.read(dayOffsetProvider.notifier).set(action == 'tomorrow' ? 1 : 0);
      if (action.startsWith('today:')) ref.read(todayFocusProvider.notifier).set(action.substring(6));
      setState(() => _selectTab(0));
      reached();
      return;
    }
    if (action == 'premium') {
      PaywallPage.open(context, source ?? (campaign == null ? 'push' : 'offer_push'));
      return;
    }
    if (action == 'birth') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BirthDetailsPage()));
      return;
    }
    // A single planet's card for today ("planet:<area>") over the Today tab.
    if (action.startsWith('planet:')) {
      setState(() => _selectTab(0));
      openFeature(context, 'planet_story', (_) => PlanetStoryPage(initialArea: action.substring(7)), source: source);
      reached();
      return;
    }
    if (const {
      DiscoveryFeature.sky,
      DiscoveryFeature.worship,
      DiscoveryFeature.week,
      DiscoveryFeature.festival,
      'calendar',
      DiscoveryFeature.fasts,
      DiscoveryFeature.match,
      DiscoveryFeature.muhurta,
      DiscoveryFeature.dateCheck,
      DiscoveryFeature.yogas,
      DiscoveryFeature.dasha,
      DiscoveryFeature.solar,
      DiscoveryFeature.dhruvVoice,
      DiscoveryFeature.dhruvPhoto,
      'love',
    }.contains(action)) {
      setState(() => _selectTab(0));
      unawaited(openDiscoveredFeature(
        context,
        ref,
        action,
        source: source ?? 'notification',
        onReached: reached,
        selectTab: (tab) => setState(() {
          _disarmBack();
          _selectTab(tab);
        }),
      ));
      return;
    }
    final i = action == 'dhruv' ? 2 : _tabNames.indexOf(action);
    if (i < 0) return;
    reached();
    if (i == 1 || i == 3) Navigator.of(context).popUntil((route) => route.isFirst);
    if (i == 2) Navigator.of(context).popUntil((route) => route.isFirst);
    if (i == 3 && source != null) {
      recordFeatureOpen(context, DiscoveryFeature.sounds, source: source);
    }
    setState(() {
      _selectTab(i);
      if (i == 2) _askTopic = null; // an answer to Dhruv's message is not about a screen
    });
    if (i == 2) _dhruvOpened(); // also when he was already on screen
  }

  Future<void> _acceptBubble() async {
    final pick = await ref.read(discoveryProvider.notifier).acceptBubble();
    if (!mounted || pick == null) return;
    await openDiscoveredFeature(
      context,
      ref,
      pick.feature,
      source: 'bubble',
      selectTab: (tab) => setState(() {
        _disarmBack();
        _selectTab(tab);
      }),
    );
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
    ref.listen(pushTapsProvider, (_, next) => next.whenData((numbered) {
          final (_, tap) = numbered;
          if (tap.campaign == null && isExtraPushAction(tap.action)) {
            unawaited(ref.read(discoveryProvider.notifier).recordExtraPush());
          }
          _openFromPush(tap.action, campaign: tap.campaign, nid: tap.nid, text: tap.text);
        }));
    ref.listen(pendingActionProvider, (_, a) {
      if (a == null) return;
      ref.read(pendingActionProvider.notifier).set(null);
      _openFromPush(a, source: 'inbox');
    });
    // A message that arrives while the app is open is shown here (Android does not show those by itself).
    ref.listen(pushForegroundProvider, (_, next) => next.whenData((m) {
          ref.invalidate(inboxProvider);
          if (m.campaign == null && m.dhruv == null && m.action != 'premium' && isExtraPushAction(m.action)) {
            unawaited(ref.read(discoveryProvider.notifier).recordExtraPush());
          }
          if (m.dhruv case final push?) {
            unawaited(ref.read(askProvider.notifier).reload(conversationId: push.conversationId));
            if (_dhruvVisible) ref.read(dhruvSeenProvider).opened(); // it appears in front of the person
            return; // The native service posts the Android notification.
          }
          final a = m.action;
          ref.read(toasterProvider).push(m.title, m.body, openLabel: ref.read(settingsProvider).s.open, onOpen: a == null ? null : () => _openFromPush(a, campaign: m.campaign, nid: m.nid, text: m.text));
          if (m.nid != null) unawaited(_refreshPlan(opened: false)); // what was notified today has changed
        }));
    ref.listen(settingsProvider.select((s) => s.lang), (_, _) => unawaited(createNotifyChannels(ref.read(settingsProvider).s)));
    ref.listen(extraTipsProvider, (_, _) {
      unawaited(ref.read(discoveryProvider.notifier).syncNotifications());
    });
    ref.listen(inboxProvider, (_, next) {
      next.whenData((inbox) {
        final todayKey = discoveryDayKey(ref.read(nowProvider)());
        if (_recordedInboxExtraDay == todayKey) return;
        for (final item in inbox.items) {
          if (discoveryDayKey(item.at) != todayKey) continue;
          if (!isExtraPushAction(item.action)) continue;
          _recordedInboxExtraDay = todayKey;
          unawaited(ref.read(discoveryProvider.notifier).recordExtraPush(item.at));
          break;
        }
      });
    });
    ref.listen(profilesProvider.select((profiles) => profiles.value?.firstOrNull?.id), (previous, next) {
      if (next != null && next != previous && ref.read(askProvider).needsBirth) {
        unawaited(ref.read(askProvider.notifier).load());
      }
    });
    final unread = ref.watch(askProvider.select((a) => a.welcomePending));
    final updateReady = ref.watch(appMomentsProvider.select((m) => m.updateReady));
    final bubble = ref.watch(discoveryProvider.select((d) => d.activeBubble));
    final isCurrentRoute = ModalRoute.of(context)?.isCurrent ?? true;
    _noticeVisibleTab(isCurrentRoute);
    final showBubble = ref.watch(authProvider.select((a) => a.user?.openStart)) != true && _tab == 0 && !updateReady && isCurrentRoute && bubble != null;
    final s = ref.watch(settingsProvider).s;
    final largeTabText = MediaQuery.textScalerOf(context).scale(12) > 18;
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
            // Discovery bubble above AskBar on Today when safe.
            if (showBubble)
              DhruvBubble(
                pick: bubble,
                s: s,
                onShowMe: () => unawaited(_acceptBubble()),
                onDismiss: () => unawaited(ref.read(discoveryProvider.notifier).dismissBubble()),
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
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: largeTabText ? 0 : 3),
                            child: () {
                              final style = TextStyle(fontSize: 12, height: 1.3, fontWeight: _tab == i ? FontWeight.w700 : FontWeight.w500, color: _tab == i ? Night.text : Night.muted);
                              if (!largeTabText) {
                                return FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(items[i].$2, style: style),
                                );
                              }
                              return LayoutBuilder(
                                builder: (context, labelBox) {
                                  final scaler = MediaQuery.textScalerOf(context);
                                  final dir = Directionality.of(context);
                                  double widthOf(String value) => (TextPainter(
                                    text: TextSpan(text: value, style: style),
                                    textScaler: scaler,
                                    textDirection: dir,
                                    maxLines: 1,
                                  )..layout()).width;
                                  final label = items[i].$2;
                                  if (widthOf(label) <= labelBox.maxWidth) {
                                    return Text(
                                      label,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      style: style,
                                    );
                                  }
                                  final chars = label.characters.toList();
                                  for (var cut = 1; cut < chars.length; cut++) {
                                    final first = chars.take(cut).join();
                                    final second = chars.skip(cut).join();
                                    if (widthOf(first) <= labelBox.maxWidth &&
                                        widthOf(second) <= labelBox.maxWidth) {
                                      final line = style.copyWith(height: 1.1);
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(first, textAlign: TextAlign.center, style: line),
                                          Text(second, textAlign: TextAlign.center, style: line),
                                        ],
                                      );
                                    }
                                  }
                                  return FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(label, style: style),
                                  );
                                },
                              );
                            }(),
                          ),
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
    if (i == 1 || i == 2) ref.read(notifyPlanProvider.notifier).featureOpened(i == 1 ? 'chart' : 'ask');
    if (i == 3) {
      unawaited(ref.read(discoveryProvider.notifier).markOpened(DiscoveryFeature.sounds));
    }
    if (i != 0) {
      _bubbleTimer?.cancel();
    } else if (ref.read(discoveryProvider).activeBubble == null) {
      _scheduleBubbleCheck();
    }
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
