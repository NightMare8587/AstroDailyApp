import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/toast.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../chart/chart_screen.dart';
import '../me/me_screen.dart';
import '../sounds/sounds_screen.dart';
import '../premium/paywall_page.dart';
import '../calendar/calendar_page.dart';
import '../calendar/week_page.dart';
import '../worship/worship_page.dart';
import '../sky/sky_page.dart';
import '../today/planet_story_page.dart';
import '../today/today_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> with WidgetsBindingObserver {
  static const _tabNames = ['today', 'chart', 'ask', 'sounds', 'me'];
  int _tab = 0;
  bool _askOpened = false; // the chat starts (and may create a conversation on the server) only once it is opened

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Notifications are on by default; this is the one moment the phone's permission question is asked.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askForPushOnce(ref);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(inboxProvider); // messages may have come while it was away
  }

  /// A tapped notification names a screen (the push's click_action). Unknown names are ignored.
  void _openFromPush(String action) {
    ref.read(analyticsProvider).event(AnalyticsEvent.pushOpen, {'action': action});
    if (action == 'premium') {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PaywallPage()));
      return;
    }
    // The Sky page, or one planet's card for today ("planet:<area>"), over the Today tab.
    if (action == 'sky' || action.startsWith('planet:')) {
      setState(() => _tab = 0);
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => action == 'sky' ? const SkyPage() : PlanetStoryPage(initialArea: action.substring(7)),
      ));
      return;
    }
    if (action == 'worship') {
      setState(() => _tab = 0);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WorshipPage()));
      return;
    }
    if (action == 'week') {
      setState(() => _tab = 0);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => WeekPage(start: WeekPage.startFor(DateTime.now()))));
      return;
    }
    if (action == 'calendar') {
      setState(() => _tab = 0);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CalendarPage()));
      return;
    }
    final i = _tabNames.indexOf(action);
    if (i < 0) return;
    setState(() {
      _tab = i;
      if (i == 2) _askOpened = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pushTapsProvider, (_, next) => next.whenData(_openFromPush));
    ref.listen(pendingActionProvider, (_, a) {
      if (a == null) return;
      ref.read(pendingActionProvider.notifier).set(null);
      _openFromPush(a);
    });
    // A message that arrives while the app is open is shown here (Android does not show those by itself).
    ref.listen(pushForegroundProvider, (_, next) => next.whenData((m) {
          ref.invalidate(inboxProvider);
          final a = m.action;
          ref.read(toasterProvider).push(m.title, m.body, openLabel: ref.read(settingsProvider).s.open, onOpen: a == null ? null : () => _openFromPush(a));
        }));
    final s = ref.watch(settingsProvider).s;
    final items = [
      (Icons.auto_awesome_rounded, s.today),
      (Icons.grid_view_rounded, s.chart),
      (Icons.chat_bubble_outline_rounded, s.ask),
      (Icons.headphones_rounded, s.sounds),
      (Icons.person_outline_rounded, s.me),
    ];
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: IndexedStack(index: _tab, children: [const TodayScreen(), const ChartScreen(), if (_askOpened) const AskScreen() else const SizedBox.shrink(), const SoundsScreen(), const MeScreen()]),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Color(0xD908071A), border: Border(top: BorderSide(color: Night.line))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: _tab == i,
                    label: items[i].$2,
                    child: InkWell(
                      key: ValueKey('tab-$i'),
                      onTap: () => setState(() {
                        _tab = i;
                        if (i == 2) _askOpened = true;
                        ref.read(analyticsProvider).event(AnalyticsEvent.tabView, {'tab': _tabNames[i]});
                      }),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 34,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: _tab == i ? Night.glow : null,
                            color: _tab == i ? null : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: _tab == i ? const [BoxShadow(color: Color(0x667B5CFF), blurRadius: 14)] : null,
                          ),
                          child: Icon(items[i].$1, size: 19, color: _tab == i ? Night.night950 : Night.muted),
                        ),
                        const SizedBox(height: 3),
                        Text(items[i].$2, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _tab == i ? Night.text : Night.muted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
