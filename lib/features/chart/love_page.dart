import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../feature_open.dart';
import '../../core/api/love.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../auth/launch_screen.dart' show ZodiacRow;
import 'match_page.dart';

/// The written love and partnership reading, built from the person's own chart by the server, with the chart facts
/// behind it shown as icons.
class LovePage extends ConsumerWidget {
  const LovePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final reading = ref.watch(loveReadingProvider);
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(s.loveTitle),
      ),
      body: StarryBackground(
        child: SafeArea(
          child: reading.when(
            loading: () => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    key: ValueKey('love-loading'),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.loveWriting,
                    style: const TextStyle(color: Night.muted),
                  ),
                ],
              ),
            ),
            error: (_, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.loveFailed,
                    key: const ValueKey('love-failed'),
                    style: const TextStyle(color: Night.muted),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    key: const ValueKey('love-retry'),
                    onPressed: () => ref.invalidate(loveReadingProvider),
                    child: Text(s.tryAgain),
                  ),
                ],
              ),
            ),
            data: (r) => _Body(reading: r, lang: lang),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.reading, required this.lang});
  final LoveReading reading;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final f = reading.facts;

    Widget glyph(int sign, double size) => ShaderMask(
      shaderCallback: (r) => Night.glow.createShader(r),
      child: Text(
        ZodiacRow.glyphs[sign - 1],
        style: TextStyle(
          fontFamily: 'ZodiacSymbols',
          fontSize: size,
          height: 1.4,
          color: Colors.white,
        ),
      ),
    );

    Widget tile(Key key, Widget icon, String label, String value) => Expanded(
      child: Container(
        key: key,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        decoration: BoxDecoration(
          color: Night.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Night.line),
        ),
        child: Column(
          children: [
            SizedBox(height: 48, child: Center(child: icon)),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: Night.muted),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        Container(
          key: const ValueKey('love-header'),
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Night.line),
            gradient: const RadialGradient(
              colors: [Color(0x803A2B93), Color(0x1A140F3D)],
              radius: 0.9,
            ),
          ),
          child: Column(
            children: [
              glyph(f.lagna.number, 72),
              Text(
                s.loveAscendant.replaceAll('{s}', f.lagna.name.of(lang)),
                key: const ValueKey('love-ascendant'),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(
                const ValueKey('love-7th'),
                glyph(f.seventhSign.number, 38),
                s.love7th,
                f.seventhSign.name.of(lang),
              ),
              const SizedBox(width: 10),
              tile(
                const ValueKey('love-venus'),
                PlanetIcon('Venus', size: 44),
                f.venus.name.of(lang),
                f.venus.sign.name.of(lang),
              ),
              const SizedBox(width: 10),
              tile(
                const ValueKey('love-navamsa'),
                glyph(f.navamsaLagna.number, 38),
                s.loveNavamsa,
                f.navamsaLagna.name.of(lang),
              ),
            ],
          ),
        ),
        if (f.inSeventh.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            s.loveIn7th,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: Night.muted,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final p in f.inSeventh)
                Container(
                  key: ValueKey('love-in7th-${p.key}'),
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                  decoration: BoxDecoration(
                    color: Night.surface,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Night.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PlanetIcon(p.key, size: 30),
                      const SizedBox(width: 8),
                      Text(
                        p.name.of(lang),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Text(
          s.loveReadingTitle,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: Night.muted,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          key: const ValueKey('love-text'),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Night.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Night.line),
          ),
          child: Text(
            reading.text,
            style: const TextStyle(
              fontSize: 15,
              height: 1.6,
              color: Night.text,
            ),
          ),
        ),
        const SizedBox(height: 14),
        CompatRow(onTap: () => openFeature(context, 'match', (_) => const MatchPage())),
      ],
    );
  }
}

/// The way into Love match: on the love page, and on the Chart tab for someone whose chart cannot be drawn yet.
class CompatRow extends ConsumerWidget {
  const CompatRow({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Material(
      color: Night.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Night.line),
      ),
      child: InkWell(
        key: const ValueKey('love-compat'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.favorite_rounded, color: Night.rose),
              const SizedBox(width: 12),
              Expanded(
                child: Text(s.loveCompat, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.chevron_right_rounded, color: Night.muted),
            ],
          ),
        ),
      ),
    );
  }
}
