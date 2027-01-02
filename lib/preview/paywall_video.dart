import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/theme/tokens.dart';

/// The paywall's 20 second clip: loops with sound and Hindi captions; the corner button mutes it.
class PaywallVideo extends StatefulWidget {
  const PaywallVideo({super.key});

  @override
  State<PaywallVideo> createState() => _PaywallVideoState();
}

class _PaywallVideoState extends State<PaywallVideo> {
  // (from, to, line) in seconds of the joined clip.
  static const _captions = [
    (0.3, 2.3, 'कोई बड़ा फ़ैसला लेना है?'),
    (2.6, 4.7, 'शादी, नौकरी या पैसा,'),
    (4.8, 6.5, 'मन में सवाल तो आता ही है।'),
    (6.7, 8.1, 'ध्रुव से पूछिए।'),
    (8.3, 11.1, 'वो आपकी कुंडली देखकर बताता है क्या ठीक है,'),
    (11.4, 13.5, 'और किस बात का ध्यान रखें।'),
    (13.8, 15.5, 'और अच्छी तारीख़ भी देखिए।'),
    (16.2, 17.7, 'आगे कोई सवाल हो,'),
    (17.8, 20.2, 'तो ध्रुव से बात करते रहिए।'),
  ];

  final _video = VideoPlayerController.asset('assets/preview/paywall-hi.mp4');
  bool _sound = true;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await _video.initialize();
    await _video.setLooping(true);
    await _video.setVolume(1);
    await _video.play();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  void _toggleSound() {
    setState(() => _sound = !_sound);
    _video.setVolume(_sound ? 1 : 0);
  }

  @override
  Widget build(BuildContext context) => !_video.value.isInitialized
      ? const SizedBox.expand()
      : Stack(
          fit: StackFit.expand,
          children: [
            // Fades the clip into the star background instead of boxing it.
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Color(0x59FFFFFF), Color(0x00FFFFFF)],
                stops: [0, 0.52, 0.8, 0.97],
              ).createShader(bounds),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.mode(Color(0x33000000), BlendMode.srcATop),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, -0.6),
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: _video.value.size.width,
                      height: _video.value.size.height,
                      child: VideoPlayer(_video),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 8,
              child: ValueListenableBuilder(
                valueListenable: _video,
                builder: (context, value, _) {
                  final at = value.position.inMilliseconds / 1000;
                  final line = _captions.where((c) => at >= c.$1 && at < c.$2).firstOrNull?.$3;
                  return Text(
                    line ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Night.text,
                      shadows: [Shadow(blurRadius: 4), Shadow(blurRadius: 8)],
                    ),
                  );
                },
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top,
              right: 6,
              child: IconButton(
                onPressed: _toggleSound,
                icon: Icon(
                  _sound ? Icons.volume_up : Icons.volume_off,
                  size: 20,
                  color: Colors.white70,
                  shadows: const [Shadow(blurRadius: 6)],
                ),
              ),
            ),
          ],
        );
}
