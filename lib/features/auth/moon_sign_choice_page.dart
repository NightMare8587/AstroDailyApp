import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import 'launch_screen.dart' show ZodiacRow;
import 'setup_screen.dart' show PillButton;

/// Shown only when the birth time is unknown and the Moon changed sign on the birth date: the person picks one of the
/// two possible signs. The sign their first name points to (by its first syllable) is selected to start with.
/// Pops with the chosen sign (1..12).
class MoonSignChoicePage extends ConsumerStatefulWidget {
  const MoonSignChoicePage({
    super.key,
    required this.check,
    required this.birthDate,
    this.personName,
  });
  final MoonSignCheck check;
  final String birthDate; // YYYY-MM-DD
  final String? personName; // someone else's sign: the words name them instead of "your"

  @override
  ConsumerState<MoonSignChoicePage> createState() => _MoonSignChoicePageState();
}

class _MoonSignChoicePageState extends ConsumerState<MoonSignChoicePage> {
  late int? _picked = widget.check.nameHint?.sign;

  String _date(String lang) {
    final d = DateTime.tryParse(widget.birthDate);
    if (d == null) return widget.birthDate;
    try {
      return DateFormat('d MMMM y', lang).format(d);
    } catch (_) {
      return widget.birthDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    String name(int sign) => moonSigns[sign - 1].of(lang);

    Widget tile(int sign) {
      final on = _picked == sign;
      final hint = widget.check.nameHint;
      final fits = hint != null && hint.sign == sign;
      final syl = hint == null
          ? ''
          : hint.syllable[0].toUpperCase() + hint.syllable.substring(1);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: name(sign),
          child: GestureDetector(
            key: ValueKey('moon-choice-$sign'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _picked = sign),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
              decoration: BoxDecoration(
                color: on ? const Color(0x248B5CF6) : Night.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: on ? const Color(0xCC8B5CF6) : Night.line,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    ZodiacRow.glyphs[sign - 1],
                    style: const TextStyle(
                      fontFamily: 'ZodiacSymbols',
                      fontSize: 30,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    name(sign),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    moonSigns[sign - 1].of(lang == 'hi' ? 'en' : 'hi'),
                    style: const TextStyle(fontSize: 13, color: Night.muted),
                  ),
                  if (fits) ...[
                    const SizedBox(height: 8),
                    Text(
                      (widget.personName == null ? s.nameFits : s.nameFitsTheirs).replaceAll('{s}', syl),
                      key: const ValueKey('moon-choice-fits'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFCDBFFF),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final signs = widget.check.candidates;
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Spacer(),
                      Text(
                        widget.personName == null ? s.whichMoonTitle : s.whichMoonTheirTitle.replaceAll('{name}', widget.personName!),
                        key: const ValueKey('moon-choice-title'),
                        style: const TextStyle(
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.1,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (widget.personName == null ? s.whichMoonSub : s.whichMoonTheirSub.replaceAll('{name}', widget.personName!)).replaceAll('{date}', _date(lang)),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.55,
                          color: Night.muted,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          tile(signs[0]),
                          const SizedBox(width: 12),
                          tile(signs[1]),
                        ],
                      ),
                      const Spacer(),
                      PillButton(
                        buttonKey: const ValueKey('moon-choice-confirm'),
                        label: _picked == null
                            ? s.continueLabel
                            : s.confirmSign.replaceAll(
                                '{sign}',
                                name(_picked!),
                              ),
                        saving: false,
                        savingLabel: s.saving,
                        ready: _picked != null,
                        // a quick second tap must not also close the page underneath
                        onTap: () {
                          if (ModalRoute.of(context)?.isCurrent ?? false) {
                            Navigator.of(context).pop(_picked);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
