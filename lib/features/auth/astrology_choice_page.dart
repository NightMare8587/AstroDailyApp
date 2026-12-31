import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/models.dart';
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'setup_screen.dart' show PillButton;

/// Asked once at sign-up, outside India only: which astrology the person already knows. Pops with the answer.
class AstrologyChoicePage extends ConsumerStatefulWidget {
  const AstrologyChoicePage({super.key, this.initial, required this.onPicked});
  final AstrologyKnown? initial;
  final ValueChanged<AstrologyKnown> onPicked; // told at every tap, so going back does not lose the choice

  @override
  ConsumerState<AstrologyChoicePage> createState() => _AstrologyChoicePageState();
}

class _AstrologyChoicePageState extends ConsumerState<AstrologyChoicePage> {
  late AstrologyKnown? _picked = widget.initial;

  void _pick(AstrologyKnown value) {
    setState(() => _picked = value);
    widget.onPicked(value);
  }

  /// The app's own photo, enlarged a little so the black edge around the disk is cut off.
  Widget _picture(String planet) => Container(
        width: 92,
        height: 92,
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: planet == 'Sun' ? const Color(0x66FF9A3C) : const Color(0x55C9CCE8), blurRadius: 26)],
        ),
        child: ClipOval(
          child: Transform.scale(scale: planet == 'Sun' ? 1.27 : 1.07, child: Image.asset(
            planetArt[planet]!,
            fit: BoxFit.cover,
            cacheWidth: 384,
            errorBuilder: (_, _, _) => CustomPaint(painter: PlanetPainter(planet)),
          )),
        ),
      );

  /// One of the two cards side by side, like the two signs on the Moon sign page.
  Widget _card(AstrologyKnown value, String planet, String title, String sub) {
    final on = _picked == value;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: ValueKey('astrology-${value.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _pick(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(10, 16, 10, 18),
            decoration: BoxDecoration(
              color: on ? const Color(0x248B5CF6) : Night.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: on ? const Color(0xCC8B5CF6) : Night.line),
            ),
            child: Column(children: [
              _picture(planet),
              const SizedBox(height: 10),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.3, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.4, color: Night.muted)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _notSure(String label) {
    final on = _picked == AstrologyKnown.notSure;
    return Center(
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          key: const ValueKey('astrology-notSure'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _pick(AstrologyKnown.notSure),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: BoxDecoration(
              color: on ? const Color(0x248B5CF6) : Colors.transparent,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? const Color(0xCC8B5CF6) : Colors.transparent),
            ),
            child: Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? Night.text : const Color(0xFFCDBFFF))),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final showNote = _picked == AstrologyKnown.western || _picked == AstrologyKnown.notSure;
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 22),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Spacer(),
                  Text(s.astroKnowTitle, key: const ValueKey('astrology-title'), style: const TextStyle(fontSize: 21, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -.1)),
                  const SizedBox(height: 6),
                  Text(s.astroKnowSub, style: const TextStyle(fontSize: 13.5, height: 1.55, color: Night.muted)),
                  const SizedBox(height: 20),
                  IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _card(AstrologyKnown.vedic, 'Moon', s.astroVedic, s.astroVedicSub),
                      const SizedBox(width: 12),
                      _card(AstrologyKnown.western, 'Sun', s.astroWestern, s.astroWesternSub),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  _notSure(s.astroNotSure),
                  const SizedBox(height: 8),
                  // Keeps its space, so choosing an option never moves the page.
                  AnimatedOpacity(
                    key: const ValueKey('astrology-note'),
                    duration: const Duration(milliseconds: 160),
                    opacity: showNote ? 1 : 0,
                    child: ExcludeSemantics(
                      excluding: !showNote,
                      child: Text(s.astroNote, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, height: 1.5, color: Color(0xFFCDBFFF))),
                    ),
                  ),
                  const Spacer(),
                  PillButton(
                    buttonKey: const ValueKey('astrology-continue'),
                    label: s.continueLabel,
                    saving: false,
                    savingLabel: s.saving,
                    ready: _picked != null,
                    // a quick second tap must not also close the page underneath
                    onTap: () {
                      if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop(_picked);
                    },
                  ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
