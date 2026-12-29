import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/app_moments/moment_rules.dart';
import '../../core/api/chat.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import '../ask/ask_screen.dart';
import 'worship_data.dart';

const japaRound = 108;

String japaKey(DateTime d) => 'japa:${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Today's worship, full screen: the deity of the weekday, a mantra with its meaning, a 108 counter for the japa, and the
/// colour and offering that tradition gives for the day. The count is kept on the phone for the day only.
class WorshipPage extends ConsumerStatefulWidget {
  const WorshipPage({super.key, this.now});
  final DateTime? now; // for tests; the screen shows today otherwise
  @override
  ConsumerState<WorshipPage> createState() => _WorshipPageState();
}

class _WorshipPageState extends ConsumerState<WorshipPage> {
  late final DateTime _day = widget.now ?? DateTime.now();
  late int _count = _read();

  int _read() {
    try {
      return ref.read(sharedPreferencesProvider).getInt(japaKey(_day)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  void _save() {
    try {
      ref.read(sharedPreferencesProvider).setInt(japaKey(_day), _count);
    } catch (_) {}
  }

  void _tap() {
    if (_count >= japaRound) return;
    setState(() => _count++);
    _save();
    if (_count == japaRound) {
      HapticFeedback.mediumImpact();
      unawaited(ref.read(appMomentsProvider.notifier).triggerReview(ReviewTrigger.japaDone));
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _reset() {
    setState(() => _count = 0);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final w = Worship.of(_day);
    final done = _count >= japaRound;
    final signedIn = ref.watch(authProvider).user != null;
    final reminder = ref.watch(worshipReminderProvider);
    final pushOn = ref.watch(pushServiceProvider) != null;

    Widget info(String title, String text) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: .28), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: .12))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 12, letterSpacing: .6, color: w.glow.withValues(alpha: .85), fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(text, style: const TextStyle(fontSize: 15, height: 1.4)),
          ]),
        );

    return Scaffold(
      body: StarryBackground(
        // The day's own colours as a tint, with the stars showing through.
        child: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [for (final c in w.sky) c.withValues(alpha: .5)])),
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(22, 8, 22, 28), children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(key: const ValueKey('worship-close'), onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.close_rounded)),
            ),
            Text(w.day(lang), key: const ValueKey('worship-day'), style: TextStyle(fontSize: 14, letterSpacing: 1.2, color: w.glow, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(w.deity(lang), key: const ValueKey('worship-deity'), style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, height: 1.1, shadows: [Shadow(color: w.glow.withValues(alpha: .55), blurRadius: 26)])),
            const SizedBox(height: 22),
            Text(w.mantra, key: const ValueKey('worship-mantra'), style: const TextStyle(fontSize: 30, height: 1.4, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(w.roman, style: TextStyle(fontSize: 15, color: w.glow.withValues(alpha: .9), fontStyle: FontStyle.italic)),
            const SizedBox(height: 8),
            Text(w.meaning(lang), style: const TextStyle(fontSize: 15, height: 1.45, color: Night.muted)),
            const SizedBox(height: 26),
            Center(
              child: GestureDetector(
                key: const ValueKey('japa-tap'),
                onTap: _tap,
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: 220,
                  height: 220,
                  child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    // a soft glow in the day's colour behind the ring
                    Positioned(
                      left: -46,
                      top: -46,
                      right: -46,
                      bottom: -46,
                      child: DecoratedBox(
                        key: const ValueKey('worship-aura'),
                        decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [w.glow.withValues(alpha: .34), w.glow.withValues(alpha: 0)], stops: const [.25, 1])),
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      height: 220,
                      child: CircularProgressIndicator(value: _count / japaRound, strokeWidth: 6, backgroundColor: Colors.white.withValues(alpha: .14), color: w.glow),
                    ),
                    Container(width: 190, height: 190, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: .25))),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('$_count', key: const ValueKey('japa-count'), style: const TextStyle(fontSize: 54, fontWeight: FontWeight.w800, height: 1)),
                      Text('/ $japaRound', style: const TextStyle(fontSize: 14, color: Night.muted)),
                      const SizedBox(height: 8),
                      Text(done ? s.japaDone : s.japaTap, key: const ValueKey('japa-hint'), style: TextStyle(fontSize: 12.5, color: w.glow)),
                    ]),
                  ]),
                ),
              ),
            ),
            if (_count > 0)
              Center(child: TextButton(key: const ValueKey('japa-reset'), onPressed: _reset, child: Text(s.japaReset, style: TextStyle(color: w.glow)))),
            const SizedBox(height: 14),
            info(s.colourOfDay.toUpperCase(), w.colour(lang)),
            info(s.offeringOfDay.toUpperCase(), w.offering(lang)),
            Container(
              key: const ValueKey('worship-facts'),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .28), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: .12))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.didYouKnow.toUpperCase(), style: TextStyle(fontSize: 12, letterSpacing: .6, color: w.glow.withValues(alpha: .9), fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                for (final f in w.facts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: w.glow.withValues(alpha: .16), borderRadius: BorderRadius.circular(99)),
                        child: Text(f.kind.label(lang), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: w.glow)),
                      ),
                      const SizedBox(height: 4),
                      Text(f.text(lang), style: const TextStyle(fontSize: 14, height: 1.45)),
                    ]),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: AskAboutButton(
                  topic: AskTopic(
                    source: 'worship',
                    label: s.worshipTopic.replaceAll('{day}', w.day(lang)).replaceAll('{deity}', w.deity(lang)),
                    note: s.worshipTopicNote(w.roman, w.meaning(lang)),
                    starters: s.askStarters('worship'),
                  ),
                ),
              ),
            ),
            if (signedIn && pushOn)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .28), borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white.withValues(alpha: .12))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.worshipReminder, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(s.worshipReminderNote, style: const TextStyle(fontSize: 12.5, color: Night.muted, height: 1.4)),
                    ]),
                  ),
                  Switch(
                    key: const ValueKey('worship-reminder'),
                    value: reminder.value ?? false,
                    onChanged: reminder.isLoading
                        ? null
                        : (on) async {
                            final toaster = ref.read(toasterProvider);
                            try {
                              await ref.read(worshipReminderProvider.notifier).set(on);
                              if (ref.read(worshipReminderProvider.notifier).denied) toaster.info(s.notifyDenied, key: const ValueKey('worship-denied'));
                            } catch (_) {
                              toaster.error(s.loadError, key: const ValueKey('worship-error'));
                            }
                          },
                  ),
                ]),
              ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .34), borderRadius: BorderRadius.circular(12)),
              child: Text(s.worshipNote, key: const ValueKey('worship-note'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Color(0xFFE6E4FA), height: 1.5)),
            ),
          ]),
        ),
      ),
      ),
    );
  }
}

/// The card on Today that opens the worship screen: the weekday, the deity and a line about what is inside.
class WorshipCard extends ConsumerWidget {
  const WorshipCard({super.key});

  /// A slim row in the screen's own card tone. The day's colour shows only in the small circle: the page's glow is for
  /// the score ring and the one Premium button.
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final w = Worship.of(DateTime.now());
    return Material(
      key: const ValueKey('worship-card'),
      color: Night.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openFeature(context, 'worship', (_) => const WorshipPage()),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(width: 40, height: 40, decoration: BoxDecoration(shape: BoxShape.circle, color: w.glow), child: const Icon(Icons.self_improvement_rounded, color: Color(0xFF1B1030), size: 24)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${w.day(lang)} · ${w.deity(lang)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
                Text(s.worshipSub, style: const TextStyle(fontSize: 12, color: Night.muted, height: 1.35)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ]),
        ),
      ),
    );
  }
}
