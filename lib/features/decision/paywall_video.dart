import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/billing.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';

/// The server's clip on the hard paywall, fading out at the bottom: loops with sound, captions over it, and a button for the sound. It plays only
/// while the app is in front, its page is the one on screen and [hold] is off. [waiting] stands in until the first frame.
class PaywallVideo extends ConsumerStatefulWidget {
  const PaywallVideo({super.key, required this.clip, required this.hold, required this.waiting, required this.onFailed, required this.report});
  final PaywallClip clip;
  final bool hold; // the payment sheet is up
  final Widget waiting;
  final VoidCallback onFailed;
  final void Function(String event) report; // may be called again for the same event

  @override
  ConsumerState<PaywallVideo> createState() => _PaywallVideoState();
}

class _PaywallVideoState extends ConsumerState<PaywallVideo> with WidgetsBindingObserver {
  // Pausing in the background is done here, together with the other reasons to pause.
  late final _video = VideoPlayerController.networkUrl(widget.clip.url, videoPlayerOptions: VideoPlayerOptions(allowBackgroundPlayback: true));
  bool _ready = false;
  bool _failed = false;
  bool _sound = true;
  bool _inFront = true;
  bool _onScreen = true;
  Duration _at = Duration.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = WidgetsBinding.instance.lifecycleState;
    _inFront = now == null || now == AppLifecycleState.resumed;
    _video.addListener(_watch);
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _video.initialize();
      if (!mounted) return;
      await _video.setLooping(true);
      await _video.setVolume(_sound ? 1 : 0);
      if (!mounted) return;
      setState(() => _ready = true);
      _playOrPause();
    } catch (_) {
      _fail();
    }
  }

  void _watch() {
    final now = _video.value;
    if (now.hasError) return _fail();
    if (now.position == _at) return;
    if (now.position > Duration.zero) widget.report(AnalyticsEvent.paywallVideoStart);
    // A looping player never says it has finished. Nothing here seeks, so a jump far back is the next loop.
    if (_at - now.position > now.duration ~/ 2) widget.report(AnalyticsEvent.paywallVideoEnd);
    _at = now.position;
  }

  void _fail() {
    if (_failed || !mounted) return;
    _failed = true;
    widget.report(AnalyticsEvent.paywallVideoFailed);
    widget.onFailed();
  }

  void _playOrPause() {
    if (!_ready) return;
    final play = _inFront && _onScreen && !widget.hold;
    if (play == _video.value.isPlaying) return;
    (play ? _video.play() : _video.pause()).catchError((_) => _fail());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onScreen = ModalRoute.isCurrentOf(context) ?? true;
    _playOrPause();
  }

  @override
  void didUpdateWidget(PaywallVideo old) {
    super.didUpdateWidget(old);
    _playOrPause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inFront = state == AppLifecycleState.resumed;
    _playOrPause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _video
      ..removeListener(_watch)
      ..dispose();
    super.dispose();
  }

  void _toggleSound() {
    setState(() => _sound = !_sound);
    _video.setVolume(_sound ? 1 : 0).ignore();
    if (!_sound) widget.report(AnalyticsEvent.paywallVideoMute);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return widget.waiting;
    final s = ref.watch(settingsProvider).s;
    return Stack(key: const ValueKey('hard-video'), fit: StackFit.expand, children: [
      // Fades the clip into the star background instead of boxing it.
      ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.white, Color(0x59FFFFFF), Color(0x00FFFFFF)],
          stops: [0, .52, .8, .97],
        ).createShader(bounds),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 2), // without it a thin line shows at the bottom edge
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Color(0x33000000), BlendMode.srcATop),
            child: FittedBox(
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.6), // keeps the face in the frame
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: _video.value.size.width, height: _video.value.size.height, child: VideoPlayer(_video)),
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
            final line = widget.clip.captionAt(value.position);
            if (line == null) return const SizedBox.shrink();
            return Text(
              line,
              key: const ValueKey('hard-caption'),
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3), // or it covers the face on a small phone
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
          key: const ValueKey('hard-sound'),
          tooltip: _sound ? s.videoMute : s.videoUnmute,
          onPressed: _toggleSound,
          icon: Icon(
            _sound ? Icons.volume_up : Icons.volume_off,
            size: 20,
            color: Colors.white70,
            shadows: const [Shadow(blurRadius: 6)],
          ),
        ),
      ),
    ]);
  }
}
