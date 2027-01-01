import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/theme/tokens.dart';
import 'words.dart';

/// PREVIEW ONLY. The approved trial clip on top of the paywall, bundled in the preview: it loops, starts without
/// sound, shows its captions, and stands still on one of its own frames when it cannot play.
///
/// It behaves like [PaywallVideo] in the app (fade into the page, pause when hidden), which cannot be used as it is:
/// that one streams the server's clip and starts with sound.
class PreviewClip extends StatefulWidget {
  const PreviewClip({super.key, required this.w, required this.close, this.stillAt = 3});
  final W w;
  final Widget close;
  final double stillAt; // the moment shown when there is no player: 3 is her face, 9.9 the app's dates

  @override
  State<PreviewClip> createState() => _PreviewClipState();
}

class _PreviewClipState extends State<PreviewClip> with WidgetsBindingObserver {
  VideoPlayerController? _video;
  var _sound = false;
  var _inFront = true;

  /// The parts of the clip that show the app: the dates and Dhruv's answer.
  static bool _appAt(double t) => (t >= 7.29 && t < 11.04) || (t >= 14 && t < 17.79);

  static const _lines = [
    (0.35, 1.55, 'When should I marry?', 'शादी कब करूँ?'),
    (1.7, 2.85, 'When should I change jobs?', 'नौकरी कब बदलूँ?'),
    (3.05, 3.95, 'When should I buy a home?', 'घर कब लूँ?'),
    (4.0, 5.0, 'That is what you are wondering, right?', 'यही सोच रहे हैं ना?'),
    (5.09, 5.87, 'Then look!', 'तो देखिए!'),
    (5.92, 7.27, 'Which day is a good one,', 'कौन सा दिन शुभ है,'),
    (7.47, 8.72, 'and from what time.', 'और कितने बजे से।'),
    (8.72, 9.92, 'It is all here.', 'सब यहाँ है।'),
    (11.12, 12.2, 'And that question', 'और वो सवाल,'),
    (12.23, 13.98, 'we cannot ask anyone?', 'जो किसी से हम पूछ नहीं पाते?'),
    (14.2, 15.45, 'Ask Dhruv.', 'वो ध्रुव से पूछिए।'),
    (17.84, 18.62, 'So come,', 'तो चलिए,'),
    (18.66, 20.93, 'see which date is yours.', 'देखें आपकी तारीख कौन सी है?'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    VideoPlayerController? player;
    try {
      player = VideoPlayerController.asset('assets/preview/trial.mp4');
      await player.initialize();
      await player.setLooping(true);
      await player.setVolume(0);
      if (!mounted) return await player.dispose();
      setState(() => _video = player);
      _playOrPause();
    } catch (_) {
      player?.dispose().ignore(); // the still frame stays
    }
  }

  void _playOrPause() {
    final video = _video;
    if (video == null) return;
    final play = _inFront && (ModalRoute.isCurrentOf(context) ?? true);
    (play ? video.play() : video.pause()).ignore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _playOrPause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) return;
    _inFront = state == AppLifecycleState.resumed;
    _playOrPause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    if (video == null) return _frame(context, widget.stillAt);
    return ValueListenableBuilder(
      valueListenable: video,
      builder: (context, value, _) => _frame(context, value.position.inMilliseconds / 1000),
    );
  }

  Widget _frame(BuildContext context, double t) {
    final app = _appAt(t);
    final status = MediaQuery.paddingOf(context).top;
    final line = _lines.where((l) => t >= l.$1 && t < l.$2).firstOrNull;
    return LayoutBuilder(builder: (context, c) {
      // The clip is 2 : 3. Her face, or the app's screen, must always fit in the room left under the status bar;
      // when it cannot at full width, the whole picture gets smaller and its sides fade.
      final top = app ? .11 : .13; // where the face or the app screen starts, as a part of the picture's height
      final need = app ? .66 : .47; // the app screens keep a strip under them for the caption // and how much of the height it takes
      var width = c.maxWidth;
      final room = c.maxHeight - status;
      // A box taller than the picture (a short offer line leaves more room) is covered, cropping the sides a little.
      // Otherwise the picture stops short of the box, with a hard edge above the fade.
      if (room < need * width * 1.5) {
        width = room / (need * 1.5);
      } else if (width * 1.5 < c.maxHeight) {
        width = c.maxHeight / 1.5;
      }
      final height = width * 1.5;
      // Move up until the part that matters starts just under the status bar.
      final up = (top * height - status).clamp(0.0, (height - c.maxHeight).clamp(0.0, double.infinity));
      final Widget picture = _video == null
          ? Image.asset(app ? 'assets/preview/still_app.jpg' : 'assets/preview/still_face.jpg', fit: BoxFit.fill, gaplessPlayback: true)
          : VideoPlayer(_video!);
      Widget fade(Widget child, Alignment from, Alignment to, List<double> stops) => ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: from,
              end: to,
              colors: const [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
              stops: stops,
            ).createShader(bounds),
            child: child,
          );
      final side = width < c.maxWidth - 1;
      return Stack(key: const ValueKey('paywall-clip'), fit: StackFit.expand, children: [
        fade(
          ClipRect(
            child: Stack(children: [
              Positioned(
                left: (c.maxWidth - width) / 2,
                top: -up,
                width: width,
                height: height,
                child: side ? fade(picture, Alignment.centerLeft, Alignment.centerRight, const [0, .12, .88, 1]) : picture,
              ),
            ]),
          ),
          Alignment.topCenter,
          Alignment.bottomCenter,
          const [0, .001, .8, 1],
        ),
        Positioned(top: status, right: 8, child: widget.close),
        // The clip shows the same dates to everyone: say so while they are on the screen.
        if (app) Positioned(
          top: status + 12,
          left: 24,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(color: const Color(0x8007061A), borderRadius: BorderRadius.circular(8)),
            child: Text(widget.w.example, style: const TextStyle(fontSize: 13, height: 1.2, color: Night.text)),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 0,
          child: QuietButton(
            key: const ValueKey('clip-sound'),
            tooltip: _sound ? widget.w.mute : widget.w.unmute,
            onPressed: () {
              setState(() => _sound = !_sound);
              _video?.setVolume(_sound ? 1 : 0).ignore();
            },
            child: Icon(_sound ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                size: 18, color: Night.text.withValues(alpha: .85), shadows: const [Shadow(blurRadius: 4)]),
          ),
        ),
        if (line != null)
          Positioned(
            left: 68,
            right: 68,
            bottom: 12,
            child: Text(
              widget.w.lang == 'hi' ? line.$4 : line.$3,
              key: const ValueKey('clip-caption'),
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w500, color: Night.text, shadows: [Shadow(blurRadius: 4), Shadow(blurRadius: 8)]),
            ),
          ),
      ]);
    });
  }
}

/// A corner control on top of the clip: a light icon on a scrim that fades out, so it stays quiet and can still be
/// seen on any frame. The tap area is 48 px.
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.tooltip, required this.onPressed, required this.child});
  final String tooltip;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        icon: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            gradient: RadialGradient(colors: [Color(0x73000000), Color(0x59000000), Color(0x00000000)], stops: [0, .45, 1]),
          ),
          child: child,
        ),
      );
}

/// A thin cross, 20 px, with a soft shadow. The icon font has no thin one.
class ThinCross extends CustomPainter {
  const ThinCross();

  @override
  void paint(Canvas canvas, Size size) {
    void cross(Paint paint) {
      canvas.drawLine(const Offset(3, 3), Offset(size.width - 3, size.height - 3), paint);
      canvas.drawLine(Offset(size.width - 3, 3), Offset(3, size.height - 3), paint);
    }

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    cross(stroke(const Color(0x99000000), 3)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    cross(stroke(Night.text, 1.5));
  }

  @override
  bool shouldRepaint(ThinCross old) => false;
}
