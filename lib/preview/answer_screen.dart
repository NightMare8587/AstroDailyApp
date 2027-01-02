import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/ask/dhruv_avatar.dart';
import 'paywall_screen.dart';
import 'preview_button.dart';

/// Preview of screen 2: Dhruv's answer arrives message by message, "When" locked. Sample text.
class AnswerScreen extends StatefulWidget {
  const AnswerScreen({super.key});

  @override
  State<AnswerScreen> createState() => _AnswerScreenState();
}

class _AnswerScreenState extends State<AnswerScreen> {
  // Sample script built from the owner's real chart; the real app must compose this from the server's chart data.
  static const _messages = <Widget>[
    _Text('Pulkit, your Hasta Moon checks details before trusting. Your work grows through people, '
        'so your new manager matters more than the title.'),
    _Text('You are in Rahu and Mars until 29 November 2027. A change suits you, but don\'t rush. '
        'Get pay and role in writing.'),
    _Text('Jupiter starts right after, for 16 years. Choosing the right week now matters.'),
    _LockedWhen(),
  ];
  int _shown = 0;
  Timer? _timer;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _next();
  }

  /// Longer messages take longer to "type".
  void _next() {
    final last = _shown == 0 ? null : _messages[_shown - 1];
    final read = last is _Text ? last.text.length * 18 : 0;
    _timer = Timer(Duration(milliseconds: 900 + read), () {
      setState(() => _shown++);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
      if (_shown < _messages.length) _next();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Night.night950,
    body: StarryBackground(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Header(),
              const SizedBox(height: 20),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  children: [
                    const _Question('Should I take the new job?'),
                    const SizedBox(height: 16),
                    for (final message in _messages.take(_shown)) _Incoming(child: message),
                    if (_shown < _messages.length) const _Incoming(child: _Typing()),
                  ],
                ),
              ),
              Visibility.maintain(
                visible: _shown == _messages.length,
                child: PreviewButton(
                  label: 'See my dates',
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PaywallScreen())),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      DhruvAvatar(size: 48),
      SizedBox(width: 12),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dhruv', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Night.text)),
          Text('AI astrologer', style: TextStyle(fontSize: 13, color: Night.muted)),
        ],
      ),
    ],
  );
}

/// A left-side chat bubble that slides up as it arrives.
class _Incoming extends StatelessWidget {
  const _Incoming({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 300),
    builder: (context, t, bubble) =>
        Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: bubble)),
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Card(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Night.muted.withValues(alpha: (_controller.value * 3).floor() == i ? 1 : .35),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Question extends StatelessWidget {
  const _Question(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(gradient: Night.glowDeep, borderRadius: BorderRadius.circular(22)),
      child: Text(text, style: const TextStyle(fontSize: 15, color: Colors.white)),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.highlight = false});

  final Widget child;
  final bool highlight;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10, right: 36),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Night.surface,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(6),
        topRight: Radius.circular(22),
        bottomLeft: Radius.circular(22),
        bottomRight: Radius.circular(22),
      ),
      border: Border.all(color: highlight ? Night.violet : Night.line, width: highlight ? 2 : 1),
    ),
    child: child,
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.color);

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: color));
}

class _Text extends StatelessWidget {
  const _Text(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      _Card(child: Text(text, style: const TextStyle(fontSize: 15.5, height: 1.45, color: Night.text)));
}

class _LockedWhen extends StatelessWidget {
  const _LockedWhen();

  @override
  Widget build(BuildContext context) => _Card(
    highlight: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [_Label('WHEN', Night.cyan), Icon(Icons.lock_outline, size: 20, color: Night.gold)],
        ),
        const SizedBox(height: 8),
        const Text('Your dates to say yes and to join', style: TextStyle(fontSize: 16, color: Night.text)),
        const SizedBox(height: 14),
        for (final width in const [1.0, .65])
          FractionallySizedBox(
            widthFactor: width,
            child: Container(
              height: 10,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(5)),
            ),
          ),
      ],
    ),
  );
}
