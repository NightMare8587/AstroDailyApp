import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/sounds.dart';
import '../../core/sound/sounds.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import 'player_page.dart';
import 'scene.dart';

class SoundsScreen extends ConsumerWidget {
  const SoundsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final playing = ref.watch(soundsProvider).playing;
    final tracks = ref.watch(soundTracksProvider).value ?? const <SoundTrack>[];
    bool playsIn(Scene sc) => playing != null && (playing == SoundSource.noise(sc.noise).id || tracks.any((t) => t.scene == sc.name && playing == SoundSource.track(t).id));
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), children: [
        Text(s.sounds, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
        const SizedBox(height: 18),
        for (final sc in Scene.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: GestureDetector(
              key: ValueKey('scene-${sc.name}'),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlayerPage(sc))),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  height: 160,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: Night.line)),
                  child: SceneArt(
                    sc,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(sceneName(s, sc), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(sceneLine(s, sc), style: const TextStyle(fontSize: 13, color: Color(0xCCF5F4FF))),
                          ]),
                        ),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x66000000)),
                          child: Icon(playsIn(sc) ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded, color: Colors.white),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
