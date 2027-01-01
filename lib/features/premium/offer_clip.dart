import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/i18n/open_start_strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

class OfferClip extends ConsumerStatefulWidget {
  const OfferClip({super.key, required this.hold});
  final bool hold;

  @override
  ConsumerState<OfferClip> createState() => _OfferClipState();
}

class _OfferClipState extends ConsumerState<OfferClip>
    with WidgetsBindingObserver {
  final _player = VideoPlayerController.asset(
    'assets/paywall/intro.mp4',
    videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true),
  );
  bool _ready = false;
  bool _failed = false;
  bool _sound = false;
  bool _foreground = true;
  bool _currentRoute = true;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await _player.initialize();
      if (!mounted) return;
      await _player.setLooping(true);
      if (!mounted) return;
      await _player.setVolume(_sound ? 1 : 0);
      if (!mounted) return;
      setState(() => _ready = true);
      _updatePlayback();
    } catch (_) {
      _showStill();
    }
  }

  void _showStill() {
    if (mounted && !_failed) setState(() => _failed = true);
  }

  void _updatePlayback() {
    if (!_ready || _failed) return;
    final play = _foreground && _currentRoute && !widget.hold;
    unawaited(
      (play ? _player.play() : _player.pause()).catchError(
        (Object _) => _showStill(),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _currentRoute = ModalRoute.isCurrentOf(context) ?? true;
    _updatePlayback();
  }

  @override
  void didUpdateWidget(OfferClip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hold != widget.hold) _updatePlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _updatePlayback();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_player.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    return ValueListenableBuilder(
      valueListenable: _player,
      builder: (context, value, _) {
        final playing = _ready && !_failed && !value.hasError;
        final elapsed = playing ? value.position.inMilliseconds / 1000 : 0.0;
        final example =
            (elapsed >= 7.29 && elapsed < 11.04) ||
            (elapsed >= 14 && elapsed < 17.79);
        final caption = _captions
            .where((line) => elapsed >= line.$1 && elapsed < line.$2)
            .firstOrNull;
        final top = MediaQuery.paddingOf(context).top;

        return Stack(
          key: const ValueKey('paywall-clip'),
          fit: StackFit.expand,
          children: [
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (bounds) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, .78, 1],
              ).createShader(bounds),
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final shownFraction = example ? .70 : .54;
                  var width = math.max(0.0, math.min(
                    bounds.maxWidth,
                    (bounds.maxHeight - top) / (1.5 * shownFraction),
                  ));
                  // A tall space is covered to its foot: the picture grows and loses a little at the sides.
                  if (width * 1.5 < bounds.maxHeight) width = bounds.maxHeight / 1.5;
                  final height = width * 1.5;
                  final crop = ((example ? .11 : .13) * height - top)
                      .clamp(0.0, math.max(0.0, height - bounds.maxHeight))
                      .toDouble();
                  return ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          top: -crop,
                          left: (bounds.maxWidth - width) / 2,
                          width: width,
                          height: height,
                          child: playing
                              ? VideoPlayer(_player)
                              : Image.asset(
                                  'assets/paywall/intro.jpg',
                                  fit: BoxFit.fill,
                                ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (example)
              Positioned(
                top: top + 12,
                left: 16,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Night.night950.withValues(alpha: .8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(s.clipExample),
                  ),
                ),
              ),
            if (caption != null)
              Positioned(
                left: 52,
                right: 52,
                bottom: 12,
                child: Text(
                  s.lang == 'hi' ? caption.$4 : caption.$3,
                  key: const ValueKey('clip-caption'),
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.3),
                  style: const TextStyle(
                    fontSize: 13,
                    shadows: [Shadow(blurRadius: 6), Shadow(blurRadius: 8)],
                  ),
                ),
              ),
            Positioned(
              right: 4,
              bottom: 0,
              child: OfferClipControl(
                key: const ValueKey('clip-sound'),
                tooltip: _sound ? s.videoMute : s.videoUnmute,
                icon: _sound
                    ? Icons.volume_up_outlined
                    : Icons.volume_off_outlined,
                onPressed: () {
                  setState(() => _sound = !_sound);
                  if (playing) {
                    unawaited(
                      _player
                          .setVolume(_sound ? 1 : 0)
                          .catchError((Object _) => _showStill()),
                    );
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class OfferClipControl extends StatelessWidget {
  const OfferClipControl({
    super.key,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });
  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(
      icon,
      size: 20,
      color: Night.text,
      shadows: const [Shadow(blurRadius: 4)],
    ),
  );
}

const _captions = [
  (.35, 1.55, 'When should I marry?', 'शादी कब करूँ?'),
  (1.7, 2.85, 'When should I change jobs?', 'नौकरी कब बदलूँ?'),
  (3.05, 3.95, 'When should I buy a home?', 'घर कब लूँ?'),
  (4.0, 5.0, 'That is what you are wondering, right?', 'यही सोच रहे हैं ना?'),
  (5.09, 5.87, 'Then look!', 'तो देखिए!'),
  (5.92, 7.27, 'Which day is a good one,', 'कौन सा दिन शुभ है,'),
  (7.47, 8.72, 'and from what time.', 'और शुभ समय कब शुरू होगा?'),
  (8.72, 9.92, 'It is all here.', 'सब यहाँ है।'),
  (11.12, 12.2, 'And that question', 'और वो सवाल,'),
  (12.23, 13.98, 'we cannot ask anyone?', 'जो किसी से हम पूछ नहीं पाते?'),
  (14.2, 15.45, 'Ask Dhruv.', 'वो ध्रुव से पूछिए।'),
  (17.84, 18.62, 'So come,', 'तो चलिए,'),
  (18.66, 20.93, 'see which date is yours.', 'देखें, आपके लिए कौन-सी तारीख शुभ है।'),
];
