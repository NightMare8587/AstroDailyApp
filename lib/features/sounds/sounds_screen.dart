import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/sounds.dart';
import '../../core/sound/sounds.dart';
import '../../core/state/providers.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/theme/tokens.dart';
import '../premium/premium_hint.dart';
import 'player_page.dart';
import 'scene.dart';

class SoundsScreen extends ConsumerWidget {
  const SoundsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final lang = ref.watch(settingsProvider).lang;
    final playing = ref.watch(soundsProvider).playing;
    final tracks = ref.watch(soundTracksProvider).value ?? const <SoundTrack>[];
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Text(s.sounds, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
        const SizedBox(height: 18),
        for (final sc in Scene.values)
          _SoundCard(
            key: ValueKey('scene-${sc.name}'),
            art: SceneArt(sc),
            title: sceneName(s, sc),
            line: sceneLine(s, sc),
            playing: playing == SoundSource.noise(sc.noise).id,
            onTap: () => open(PlayerPage.scene(sc)),
          ),
        for (final t in tracks.where((track) => !track.locked))
          _SoundCard(
            key: ValueKey('track-${t.id}'),
            art: TrackArt(t.art),
            title: t.title(lang),
            playing: playing == SoundSource.track(t).id,
            onTap: () => open(PlayerPage.track(t)),
          ),
        if (tracks.any((track) => track.locked))
          PremiumHint(key: const ValueKey('sound-track-hint'), label: s.soundsHint, source: 'sound_track'),
      ]),
    );
  }
}

/// One card of the Sounds home: a picture, a name, and a lock when it is Premium and not yet unlocked.
class _SoundCard extends StatelessWidget {
  const _SoundCard({super.key, required this.art, required this.title, this.line, required this.playing, required this.onTap});
  final Widget art;
  final String title;
  final String? line;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Container(
              height: 160,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
              child: Stack(fit: StackFit.expand, children: [
                art,
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                        if (line != null) ...[
                          const SizedBox(height: 2),
                          Text(line!, style: const TextStyle(fontSize: 13, color: Color(0xCCF5F4FF))),
                        ],
                      ]),
                    ),
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x66000000)),
                      child: Icon(playing ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded, color: Colors.white),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}
