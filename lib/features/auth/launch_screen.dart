import 'dart:async';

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
                  const Spacer(flex: 3),
                  Text(_titleLines(s.launchTitle).$1, key: const ValueKey('launch-title'), style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2)),
                  ShaderMask(
                    shaderCallback: (r) => Night.glow.createShader(r),
                    child: Text(_titleLines(s.launchTitle).$2, style: const TextStyle(fontSize: 28, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.2, color: Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  Text(s.launchSub, style: const TextStyle(fontSize: 15, height: 1.55, color: Night.muted)),
                  const SizedBox(height: 44),
                  ZodiacRow(animate: animate, hindi: s.isHindi),
                  const Spacer(flex: 4),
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

/// The twelve zodiac signs. They fade in one after another, then a soft light moves along them, with the
/// name of the lit sign underneath. With [animate] off (reduce motion, tests) they are simply all shown.
class ZodiacRow extends StatefulWidget {
  const ZodiacRow({super.key, required this.animate, required this.hindi});
  final bool animate;
  final bool hindi;

  static const glyphs = ['♈', '♉', '♊', '♋', '♌', '♍', '♎', '♏', '♐', '♑', '♒', '♓'];

  @override
  State<ZodiacRow> createState() => _ZodiacRowState();
}

class _ZodiacRowState extends State<ZodiacRow> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  Timer? _start;
  Timer? _tick;
  int _lit = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _in.forward();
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
    super.dispose();
  }

  Widget _glyph(int i) {
    final on = i == _lit;
    // Sign i starts to appear at i/16 of the intro and is fully visible 4/16 later.
    final opacity = Interval(i / 16, (i + 4) / 16, curve: Curves.easeOut).transform(_in.value);
    return Expanded(
      child: Opacity(
        opacity: opacity,
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 450),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'ZodiacSymbols',
            fontSize: 26,
            height: 1,
            color: on ? Colors.white : _faint,
            shadows: on ? const [Shadow(color: Color(0xE68B5CF6), blurRadius: 14)] : const [],
          ),
          child: Text(ZodiacRow.glyphs[i], key: ValueKey('zodiac-$i')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sign = moonSigns[_lit];
    return AnimatedBuilder(
      animation: _in,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
          child: Column(children: [
            Row(children: [for (var i = 0; i < 6; i++) _glyph(i)]),
            const SizedBox(height: 14),
            Row(children: [for (var i = 6; i < 12; i++) _glyph(i)]),
          ]),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 22,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            // The default layout centres each word in the width of the widest one while it fades, so a short word
            // (Leo) drifts in from the middle and then jumps left. Pin both words to the left edge instead.
            layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
            child: Text(widget.hindi ? sign.hi : sign.en, key: ValueKey('zodiac-name-$_lit-${widget.hindi}'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Night.muted)),
          ),
        ),
      ]),
    );
  }
}
