import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/api/sounds.dart';
import '../../core/sound/sounds.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show zodiacAnimatedProvider;
import '../premium/paywall_page.dart';
import 'scene.dart';

String sceneName(Strings s, Scene sc) => switch (sc) { Scene.sleep => s.sceneSleep, Scene.focus => s.sceneFocus, Scene.calm => s.sceneCalm };
String sceneLine(Strings s, Scene sc) => switch (sc) { Scene.sleep => s.sceneSleepLine, Scene.focus => s.sceneFocusLine, Scene.calm => s.sceneCalmLine };

/// Focus offers work-length timers; the others a sleep timer that can be off.
List<int?> timerChoices(Scene sc) => sc == Scene.focus ? [25, 45, 60] : [null, 15, 30, 60];

class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage(this.scene, {super.key});
  final Scene scene;
  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  bool _started = false;
  late SoundSource _source = SoundSource.noise(widget.scene.noise); // what the Play/Stop button works on

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ctl = ref.read(soundsProvider.notifier);
      final st = ref.read(soundsProvider);
      if (!timerChoices(widget.scene).contains(st.timerMinutes)) ctl.setTimer(timerChoices(widget.scene).first);
      if (st.playing != _source.id) await ctl.toggle(_source);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = ref.read(zodiacAnimatedProvider) && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_started) {
      _started = true;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final st = ref.watch(soundsProvider);
    final ctl = ref.read(soundsProvider.notifier);
    final sc = widget.scene;
    final on = st.playing == _source.id;
    final lang = ref.watch(settingsProvider).lang;
    final tracks = [for (final x in ref.watch(soundTracksProvider).value ?? const <SoundTrack>[]) if (x.scene == sc.name) x];
    SoundTrack? playingTrack;
    for (final x in tracks) {
      if (st.playing == SoundSource.track(x).id) playingTrack = x;
    }
    return Scaffold(
      body: SceneArt(
        sc,
        sunHeight: 0.1,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value; // 0..1 over one slow breath
            final breathIn = t < 0.5;
            final k = breathIn ? t * 2 : (1 - t) * 2; // 0..1..0
            final ease = Curves.easeInOut.transform(k);
            Duration? left;
            if (on && st.endsAt != null) {
              final ms = st.endsAt!.difference(DateTime.now()).inMilliseconds;
              left = Duration(seconds: ms <= 0 ? 0 : (ms / 1000).ceil());
            }
            return Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _Lights(t))),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: Column(children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        key: const ValueKey('player-close'),
                        style: IconButton.styleFrom(backgroundColor: const Color(0x66000000)),
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 250,
                      height: 250,
                      child: Stack(alignment: Alignment.center, children: [
                        Container(
                          width: 190 + 60 * ease,
                          height: 190 + 60 * ease,
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Night.teal.withValues(alpha: 0.25), width: 2)),
                        ),
                        Container(
                          width: 170 + 40 * ease,
                          height: 170 + 40 * ease,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0x4D000000),
                            border: Border.all(color: Night.teal.withValues(alpha: 0.7), width: 3),
                            boxShadow: [BoxShadow(color: Night.teal.withValues(alpha: 0.25 * ease), blurRadius: 30)],
                          ),
                          alignment: Alignment.center,
                          child: Text(breathIn ? s.breatheIn : s.breatheOut, key: const ValueKey('breath'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      height: 56,
                      child: left == null
                          ? null
                          : Text(_mmss(left), key: const ValueKey('countdown'), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                    ),
                    const Spacer(),
                    if (tracks.isNotEmpty) ...[
                      SizedBox(
                        height: 40,
                        child: ListView(scrollDirection: Axis.horizontal, children: [
                          for (final entry in [(null as SoundTrack?), ...tracks])
                            _SourceChip(
                              key: ValueKey(entry == null ? 'source-noise' : 'source-${entry.id}'),
                              label: entry == null ? s.soundNoise : entry.title(lang),
                              locked: entry?.locked ?? false,
                              selected: _source.id == (entry == null ? SoundSource.noise(sc.noise).id : SoundSource.track(entry).id),
                              onTap: () {
                                if (entry != null && entry.locked) {
                                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PaywallPage()));
                                  return;
                                }
                                final next = entry == null ? SoundSource.noise(sc.noise) : SoundSource.track(entry);
                                setState(() => _source = next);
                                if (st.playing != next.id) ctl.toggle(next);
                              },
                            ),
                        ]),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                      child: Column(children: [
                        Text(sceneName(s, sc).toUpperCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 3)),
                        const SizedBox(height: 6),
                        Text(sceneLine(s, sc), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Night.muted, height: 1.4)),
                      ]),
                    ),
                    if (playingTrack?.credit != null) ...[
                      const SizedBox(height: 8),
                      Text(playingTrack!.credit!, key: const ValueKey('credit'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: Night.muted)),
                    ],
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                      for (final m in timerChoices(sc))
                        GestureDetector(
                          key: ValueKey('timer-${m ?? 'off'}'),
                          onTap: () => ctl.setTimer(m),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            decoration: BoxDecoration(color: st.timerMinutes == m ? Colors.white : const Color(0x66000000), borderRadius: BorderRadius.circular(99)),
                            child: Text(m == null ? s.timerOff : s.minutesShort(m), style: TextStyle(fontWeight: FontWeight.w700, color: st.timerMinutes == m ? Night.night950 : Night.text)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        key: const ValueKey('player-toggle'),
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Night.night950, shape: const StadiumBorder()),
                        onPressed: () => ctl.toggle(_source),
                        child: Icon(on ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 30),
                      ),
                    ),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  static String _mmss(Duration d) => '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// Soft lights drifting upwards.
class _Lights extends CustomPainter {
  _Lights(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = Random(11);
    for (var i = 0; i < 22; i++) {
      final x = rnd.nextDouble() * size.width;
      final speed = 0.4 + rnd.nextDouble() * 0.6;
      final phase = rnd.nextDouble();
      final y = size.height * (1 - ((t * speed + phase) % 1));
      final r = 1.5 + rnd.nextDouble() * 2.5;
      canvas.drawCircle(Offset(x + sin((t + phase) * 2 * pi) * 12, y), r, Paint()..color = Colors.white.withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(_Lights old) => old.t != t;
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({super.key, required this.label, required this.locked, required this.selected, required this.onTap});
  final String label;
  final bool locked, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: selected ? Colors.white : const Color(0x66000000), borderRadius: BorderRadius.circular(99)),
          child: Row(children: [
            if (locked) ...[Icon(Icons.lock_rounded, size: 14, color: selected ? Night.night950 : Night.muted), const SizedBox(width: 6)],
            Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? Night.night950 : Night.text)),
          ]),
        ),
      );
}
