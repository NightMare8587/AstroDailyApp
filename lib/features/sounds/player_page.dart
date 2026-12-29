import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/api/sounds.dart';
import '../../core/sound/sounds.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show zodiacAnimatedProvider;
import 'scene.dart';

String sceneName(Strings s, Scene sc) => switch (sc) { Scene.sleep => s.sceneSleep, Scene.focus => s.sceneFocus, Scene.calm => s.sceneCalm };
String sceneLine(Strings s, Scene sc) => switch (sc) { Scene.sleep => s.sceneSleepLine, Scene.focus => s.sceneFocusLine, Scene.calm => s.sceneCalmLine };

/// Focus offers work-length timers; the others a sleep timer that can be off.
List<int?> timerChoices(Scene? sc) => sc == Scene.focus ? [25, 45, 60] : [null, 15, 30, 60];

/// The full-screen player for one of the three scenes (its generated noise) or for one library track.
class PlayerPage extends ConsumerStatefulWidget {
  const PlayerPage.scene(Scene this.scene, {super.key}) : track = null;
  const PlayerPage.track(SoundTrack this.track, {super.key}) : scene = null;
  final Scene? scene;
  final SoundTrack? track;
  @override
  ConsumerState<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends ConsumerState<PlayerPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10));
  bool _started = false;
  late final SoundSource _source = widget.scene != null ? SoundSource.noise(widget.scene!.noise) : SoundSource.track(widget.track!);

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
    final title = sc != null ? sceneName(s, sc) : widget.track!.title(lang);
    final line = sc != null ? sceneLine(s, sc) : widget.track!.credit;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ctl.stop();
      },
      child: Scaffold(
      body: _Backdrop(
        scene: sc,
        track: widget.track,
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
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                      child: Column(children: [
                        Text(title.toUpperCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 3)),
                        if (line != null) ...[
                          const SizedBox(height: 6),
                          Text(line, key: widget.track != null ? const ValueKey('credit') : null, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Night.muted, height: 1.4)),
                        ],
                      ]),
                    ),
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

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.scene, required this.track, required this.child});
  final Scene? scene;
  final SoundTrack? track;
  final Widget child;

  @override
  Widget build(BuildContext context) => scene != null ? SceneArt(scene!, sunHeight: 0.1, child: child) : TrackArt(track!.art, child: StarField(child: child)); // the scenes already draw their own stars
}
