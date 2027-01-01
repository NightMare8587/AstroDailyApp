import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/state/auth.dart';
import '../core/state/providers.dart';
import '../core/theme/theme.dart';
import '../core/theme/tokens.dart';
import '../core/toast.dart';
import '../features/shell/shell.dart';
import 'answers.dart';
import 'chooser.dart';
import 'fakes.dart';
import 'first_answer.dart';
import 'flags.dart';
import 'main_chart.dart';
import 'paywall_route.dart';
import 'premium_card.dart';
import 'question.dart';
import 'reminder.dart';
import 'reply.dart';
import 'session.dart';
import 'words.dart';

/// PREVIEW ONLY. The dummy app. "Start again" throws everything away and begins at the chooser.
class PreviewApp extends StatefulWidget {
  const PreviewApp({super.key, required this.prefs, this.extra = const []});
  final SharedPreferences prefs;
  final List<Override> extra; // tests replace the sound player

  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  var _run = 0;
  var _session = PreviewSession(lang: 'en', trialAd: false);
  var _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    previewBuild26 = true;
    previewPaywall = PreviewPaywallRoute.open;
  }

  Future<void> _begin(PreviewSession next) async {
    await widget.prefs.clear();
    await widget.prefs.setString('lang', next.lang);
    await widget.prefs.setInt('rashi', 4);
    await widget.prefs.setBool('city_asked', true);
    if (!mounted) return;
    setState(() {
      _run++;
      _session = next;
      _navigator = GlobalKey<NavigatorState>();
    });
  }

  void _restart() => _begin(PreviewSession(lang: 'en', trialAd: false));

  @override
  Widget build(BuildContext context) => ProviderScope(
        key: ValueKey(_run),
        overrides: [...previewOverrides(_session, widget.prefs), ...widget.extra],
        child: Consumer(builder: (context, ref, _) {
          final lang = ref.watch(settingsProvider.select((s) => s.lang));
          return MaterialApp(
            title: 'AD Preview',
            navigatorKey: _navigator,
            scaffoldMessengerKey: ref.watch(toasterProvider).messengerKey,
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            darkTheme: buildTheme(),
            themeMode: ThemeMode.dark,
            locale: Locale(lang),
            supportedLocales: const [Locale('en'), Locale('hi')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => _Strip(onTap: () => _menu(ref), child: child!),
            home: _Flow(session: _session, onChoose: (ad, l) => _begin(PreviewSession(lang: l, trialAd: ad, stage: Stage.question)), onSignedOut: _restart),
          );
        }),
      );

  void _menu(WidgetRef ref) {
    final context = _navigator.currentState?.overlay?.context;
    if (context == null) return;
    final session = _session;
    final trial = session.plan == 'monthly' && !session.charged;
    void back() => _navigator.currentState!.popUntil((r) => r.isFirst);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Night.dusk,
      showDragHandle: true,
      builder: (sheet) {
        Widget item(String key, IconData icon, String title, String line, VoidCallback? onTap) => ListTile(
              key: ValueKey(key),
              enabled: onTap != null,
              leading: Icon(icon),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(line, style: const TextStyle(fontSize: 12.5)),
              onTap: onTap == null
                  ? null
                  : () {
                      Navigator.pop(sheet);
                      onTap();
                    },
            );
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Preview controls (not part of the app)', style: TextStyle(color: Night.gold, fontSize: 13, fontWeight: FontWeight.w700)),
            item('menu-restart', Icons.restart_alt_rounded, 'Start again', 'Back to the two kinds of user', _restart),
            item(
              'menu-day5',
              Icons.notifications_active_rounded,
              'Day 5: show the reminder',
              trial ? dm(remindOn, 'en') : 'Only during the 7-day trial',
              trial && !session.cancelled
                  ? () => _navigator.currentState!.push(MaterialPageRoute<void>(
                        builder: (route) => PreviewReminder(
                            lang: session.lang,
                            onTap: () {
                              back();
                              ref.read(pendingActionProvider.notifier).set('me');
                            }),
                      ))
                  : null,
            ),
            item(
              'menu-manage',
              Icons.credit_card_rounded,
              'Manage or cancel (pretend Google Play)',
              session.premium ? (session.cancelled ? 'Cancelled' : 'Active') : 'Nothing bought yet',
              session.premium ? () => showPreviewPlay(context, ref) : null,
            ),
            item(
              'menu-skip',
              Icons.fast_forward_rounded,
              'Jump past the trial',
              trial ? '${dm(chargeOn, 'en')}: ${session.cancelled ? 'nothing is charged' : '₹299 is charged'}' : 'Only during the 7-day trial',
              trial
                  ? () {
                      back();
                      session.endTrial();
                      refreshAccess(ref);
                    }
                  : null,
            ),
          ]),
        );
      },
    );
  }
}

/// The strip above every screen. It takes its own room, so it never covers the app.
class _Strip extends StatelessWidget {
  const _Strip({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: previewStrip, builder: (context, shown, _) => !shown ? child : Column(children: [
        Material(
          color: const Color(0xFF3B2F12),
          child: InkWell(
            key: const ValueKey('preview-strip'),
            onTap: onTap,
            onLongPress: onTap,
            child: Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: const SizedBox(
                height: 30,
                width: double.infinity,
                child: Center(
                  child: Text('PREVIEW · no real payment · tap for menu', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Night.gold)),
                ),
              ),
            ),
          ),
        ),
        Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
      ]));
}

/// The person's first visit, one stage at a time, then the app.
class _Flow extends ConsumerWidget {
  const _Flow({required this.session, required this.onChoose, required this.onSignedOut});
  final PreviewSession session;
  final void Function(bool trialAd, String lang) onChoose;
  final VoidCallback onSignedOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Sign out and delete, in Me, have nowhere else to go here.
    ref.listen(authProvider.select((a) => a.status), (before, now) {
      if (before == AuthStatus.signedIn && now == AuthStatus.signedOut) onSignedOut();
    });
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final lang = session.lang;
        void paywall([String source = 'first']) => PreviewPaywallRoute.open(context, source);
        switch (session.stage) {
          case Stage.chooser:
            return PreviewChooser(onChoose: onChoose);
          case Stage.question:
            return PreviewQuestion(
              lang: lang,
              onAnswer: (choice) {
                session.choice = choice;
                session.go(Stage.answer);
              },
            );
          case Stage.answer:
            return PreviewFirstAnswer(
              lang: lang,
              answer: previewAnswer(session.choice),
              arriving: true,
              onFollowUp: (q) {
                session.question = q;
                session.go(Stage.reply);
              },
            );
          case Stage.reply:
            return const PreviewReply();
          case Stage.locked:
            return PopScope(
              canPop: false,
              child: PreviewFirstAnswer(
                lang: lang,
                answer: previewAnswer(session.choice),
                onTrial: () => paywall(),
                onChart: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PreviewMainChart(lang: lang, onTrial: paywall))),
              ),
            );
          case Stage.app:
            return const Shell();
        }
      },
    );
  }
}
