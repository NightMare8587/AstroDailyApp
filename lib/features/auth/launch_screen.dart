import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../legal/legal_web_page.dart';

/// Tests turn the zodiac animation off (a looping timer would keep them from ever settling).
final zodiacAnimatedProvider = Provider<bool>((ref) => true);

const _faint = Color(0xFF6F6C99);

/// The first screen for someone who is signed out: the sky, one promise, and a Google button.
class LaunchScreen extends ConsumerWidget {
  const LaunchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final auth = ref.watch(authProvider);
    final problem = switch (auth.problem) {
      AuthProblem.network => s.signInNetwork,
      AuthProblem.failed => s.signInFailed,
      AuthProblem.none => null,
    };
    final animate = ref.watch(zodiacAnimatedProvider) && !MediaQuery.disableAnimationsOf(context);

    Widget langPill() {
      Widget item(String code, String label) {
        final on = settings.lang == code;
        return Semantics(button: true, selected: on, label: label, child: GestureDetector(
          key: ValueKey('launch-lang-$code'),
          behavior: HitTestBehavior.opaque,
          onTap: () => ref.read(settingsProvider.notifier).setLang(code),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
            child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.muted)),
          ),
        ));
      }

      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [item('en', 'EN'), item('hi', 'हिं')]),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('ASTRODAILY', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 3)),
                    langPill(),
                  ]),
                  const Spacer(flex: 2),
                  ZodiacRow(animate: animate, hindi: s.isHindi),
                  const Spacer(flex: 2),
                  Text(_titleLines(s.launchTitle).$1, key: const ValueKey('launch-title'), style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2)),
                  ShaderMask(
                    shaderCallback: (r) => Night.glow.createShader(r),
                    child: Text(_titleLines(s.launchTitle).$2, style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2, color: Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  Text(s.launchSub, style: const TextStyle(fontSize: 15, height: 1.55, color: Night.muted)),
                  const Spacer(flex: 2),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      key: const ValueKey('sign-in'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1F1F2E),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                      ),
                      onPressed: auth.busy ? null : () => ref.read(authProvider.notifier).signIn(),
                      child: auth.busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              const Text('G', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: Night.blue)),
                              const SizedBox(width: 10),
                              Flexible(child: Text(s.continueGoogle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                            ]),
                    ),
                  ),
                  if (problem != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Center(child: Text(problem, key: const ValueKey('sign-in-problem'), textAlign: TextAlign.center, style: const TextStyle(color: Night.rose, fontSize: 14))),
                    ),
                  const SizedBox(height: 12),
                  const Center(child: LegalNote()),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The title is two sentences ("Twelve signs. One for you."); the second one gets the glow.
  static (String, String) _titleLines(String title) {
    final cuts = [title.indexOf('. '), title.indexOf('। ')].where((k) => k >= 0).toList()..sort();
    if (cuts.isEmpty) return (title, '');
    final at = cuts.first;
    return (title.substring(0, at + 1), title.substring(at + 2));
  }
}

/// The twelve zodiac signs on a slowly turning wheel with the planets circling inside it. The signs fade in one after
/// another, then a soft light moves along them, with the name of the lit sign underneath. With [animate] off (reduce
/// motion, tests) everything is simply shown and nothing moves.
class ZodiacRow extends StatefulWidget {
  const ZodiacRow({super.key, required this.animate, required this.hindi});
  final bool animate;
  final bool hindi;

  static const glyphs = ['♈', '♉', '♊', '♋', '♌', '♍', '♎', '♏', '♐', '♑', '♒', '♓'];

  @override
  State<ZodiacRow> createState() => _ZodiacRowState();
}

class _ZodiacRowState extends State<ZodiacRow> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  // Runs for a day of seconds, so a planet's angle is just value * seconds with no seam where a loop would restart.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 86400));
  Timer? _start;
  Timer? _tick;
  int _lit = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _in.forward();
      _clock.forward();
      _start = Timer(const Duration(milliseconds: 3200), () {
        _tick = Timer.periodic(const Duration(milliseconds: 1100), (_) {
          if (mounted) setState(() => _lit = (_lit + 1) % 12);
        });
      });
    } else {
      _in.value = 1;
    }
  }

  @override
  void dispose() {
    _start?.cancel();
    _tick?.cancel();
    _in.dispose();
    _clock.dispose();
    super.dispose();
  }

  static const _wheelSeconds = 120.0; // one slow turn

  @override
  Widget build(BuildContext context) {
    final sign = moonSigns[_lit];
    return AnimatedBuilder(
      animation: Listenable.merge([_in, _clock]),
      builder: (context, _) {
        final secs = _clock.value * 86400;
        final turn = secs / _wheelSeconds * 2 * math.pi;
        return Column(children: [
          Builder(builder: (context) {
            final size = math.min(MediaQuery.sizeOf(context).width - 48, 340.0);
            final k = size / 400;
            return SizedBox(
              width: size,
              height: size,
              child: ExcludeSemantics(
                child: Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _WheelPainter(secs, turn))),
                  for (var i = 0; i < 12; i++) _glyph(i, turn, k),
                ]),
              ),
            );
          }),
          const SizedBox(height: 10),
          SizedBox(
            height: 22,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Text(widget.hindi ? sign.hi : sign.en, key: ValueKey('zodiac-name-$_lit-${widget.hindi}'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Night.muted)),
            ),
          ),
        ]);
      },
    );
  }

  Widget _glyph(int i, double turn, double k) {
    final on = i == _lit;
    final a = i * math.pi / 6 - math.pi / 2 + turn;
    final x = (200 + 150 * math.cos(a)) * k;
    final y = (200 + 150 * math.sin(a)) * k;
    // Sign i starts to appear at i/16 of the intro and is fully visible 4/16 later.
    final opacity = Interval(i / 16, (i + 4) / 16, curve: Curves.easeOut).transform(_in.value);
    return Positioned(
      left: x - 18,
      top: y - 18,
      width: 36,
      height: 36,
      child: Opacity(
        opacity: opacity,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 450),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ZodiacSymbols',
            fontSize: 26 * k.clamp(.8, 1.0),
            height: 36 / (26 * k.clamp(.8, 1.0)),
            color: on ? Colors.white : _faint,
            shadows: on ? const [Shadow(color: Color(0xE68B5CF6), blurRadius: 14)] : const [],
          ),
          child: Text(ZodiacRow.glyphs[i], key: ValueKey('zodiac-$i')),
        ),
      ),
    );
  }
}

/// The wheel's rings, the planets and the star in the middle, drawn in a 400 x 400 box and scaled to fit.
class _WheelPainter extends CustomPainter {
  _WheelPainter(this.secs, this.turn);
  final double secs;
  final double turn;

  // radius, seconds per orbit, start angle (degrees), size, colours (light, mid, dark)
  static const _planets = [
    (58.0, 26.0, 10.0, 11.0, Color(0xFFFFD27A), Color(0xFFFF8A1F), Color(0xFFC2410C), true), // Sun
    (58.0, 26.0, 190.0, 7.5, Color(0xFFFFFFFF), Color(0xFFBFC3D9), Color(0xFF6D7391), false), // Moon
    (82.0, 38.0, 70.0, 5.5, Color(0xFFD9D2C3), Color(0xFF8E8678), Color(0xFF6E675A), false), // Mercury
    (82.0, 38.0, 250.0, 8.5, Color(0xFFFFF3D6), Color(0xFFE8C88A), Color(0xFFA8793A), false), // Venus
    (106.0, 52.0, 130.0, 7.0, Color(0xFFFF9D7A), Color(0xFFD6402A), Color(0xFF7A1D10), false), // Mars
    (106.0, 52.0, 310.0, 12.0, Color(0xFFF3DCB8), Color(0xFFC99A63), Color(0xFF7D5430), false), // Jupiter
    (130.0, 70.0, 40.0, 9.0, Color(0xFFF0E0A8), Color(0xFFC8A95A), Color(0xFF7D6A30), true), // Saturn (ringed)
    (130.0, 70.0, 220.0, 6.0, Color(0xFF8A86A8), Color(0xFF2B2848), Color(0xFF1B1A33), false), // Rahu
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 400);
    const c = Offset(200, 200);

    // A soft glow behind the middle.
    canvas.drawCircle(c, 70, Paint()..shader = RadialGradient(colors: [Night.violet.withValues(alpha: .35), Colors.transparent]).createShader(Rect.fromCircle(center: c, radius: 70)));

    // Outer ring in the signature gradient.
    final outer = Rect.fromCircle(center: c, radius: 190);
    canvas.drawCircle(c, 190, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Night.cyan, Night.violet, Night.pink]).createShader(outer)
      ..color = Colors.white.withValues(alpha: .7));

    final faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .11);
    for (final r in [58.0, 82.0, 106.0, 130.0]) {
      canvas.drawCircle(c, r, faint);
    }

    // Ticks between the signs, turning with them.
    final tick = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: .2);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + math.pi / 12 - math.pi / 2 + turn;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * 152, c + Offset(math.cos(a), math.sin(a)) * 190, tick);
    }

    for (final (r, period, start, sz, light, mid, dark, special) in _planets) {
      final a = start * math.pi / 180 + secs / period * 2 * math.pi;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final rect = Rect.fromCircle(center: p, radius: sz);
      final isSun = sz == 11.0;
      if (isSun) {
        canvas.drawCircle(p, sz + 6, Paint()
          ..color = const Color(0xFFFF9A2E).withValues(alpha: .6)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
      canvas.drawCircle(p, sz, Paint()..shader = RadialGradient(center: const Alignment(-.3, -.4), radius: 1, colors: [light, mid, dark], stops: const [0, .6, 1]).createShader(rect));
      if (special && !isSun) {
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(-20 * math.pi / 180);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: sz * 4.2, height: sz * 1.1), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFE3CF8F).withValues(alpha: .65));
        canvas.restore();
      }
    }

    // The star from the app icon.
    const t = 24.0, n = 5.94;
    final star = Path()
      ..moveTo(c.dx, c.dy - t)
      ..lineTo(c.dx + n, c.dy - n)
      ..lineTo(c.dx + t, c.dy)
      ..lineTo(c.dx + n, c.dy + n)
      ..lineTo(c.dx, c.dy + t)
      ..lineTo(c.dx - n, c.dy + n)
      ..lineTo(c.dx - t, c.dy)
      ..lineTo(c.dx - n, c.dy - n)
      ..close();
    canvas.drawPath(star, Paint()
      ..color = Night.violet.withValues(alpha: .7)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    canvas.drawPath(star, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Night.cyan, Night.violet, Night.pink]).createShader(Rect.fromCircle(center: c, radius: t)));
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.secs != secs;
}
