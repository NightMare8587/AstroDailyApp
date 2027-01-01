import 'package:flutter/material.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/today/today_style.dart';
import 'clip.dart';
import 'words.dart';

/// PREVIEW ONLY. The build 26 paywall: the trial clip, one title, one line under it, one button and one quiet line
/// about money. The only difference between the two kinds of user is the offer: [trial] or a plain subscription.
typedef Headline = ({String Function(W w) title, String Function(W w) sub});

final _soft = Night.text.withValues(alpha: .78);

class PreviewPaywall extends StatelessWidget {
  const PreviewPaywall({
    super.key,
    required this.lang,
    required this.headline,
    required this.trial,
    required this.onClose,
    required this.onBuy,
    this.yearly = false,
    this.stillAt = 3,
  });
  final String lang;
  final Headline headline;
  final bool trial; // came from an ad: 3 free days; organic: subscribe, no trial
  final bool yearly; // which of the two plans this person is offered; there is no switch
  final double stillAt; // pictures only: which moment of the clip
  final VoidCallback onClose, onBuy;

  @override
  Widget build(BuildContext context) {
    final w = W(lang);
    final small = MediaQuery.sizeOf(context).height < 700;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    // The one way out, besides Back.
    final close = QuietButton(
      key: const ValueKey('paywall-close'),
      tooltip: w.close,
      onPressed: onClose,
      child: const CustomPaint(size: Size.square(20), painter: ThinCross()),
    );

    final words = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(headline.title(w), style: const TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
      SizedBox(height: small ? 4 : 8),
      Text(headline.sub(w), key: const ValueKey('paywall-sub'), style: TextStyle(fontSize: 16, height: 1.4, color: _soft)),
    ]);

    // The button and what it costs, as one group. The two sentences share a line where there is room.
    final offer = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // The app's own premium button. The terms under it are small and muted, still 4.5 : 1 or better.
      GlowButton(
        key: const ValueKey('buy'),
        label: trial ? w.startTrial : w.subscribe,
        onTap: onBuy,
        fontSize: 16,
        verticalPadding: 16,
      ),
      const SizedBox(height: 8),
      // A plain patch of the page behind it: a background star on a letter this small reads as a misprint.
      ColoredBox(
        color: Night.night950,
        child: Wrap(key: const ValueKey('offer-line'), spacing: 4, children: [
          for (final part in [trial ? w.lineTrial : (yearly ? w.lineYearly : w.lineSubscribe), w.lineCancel])
            Text(part, style: const TextStyle(fontSize: 12.5, height: 1.4, color: Night.muted)),
        ]),
      ),
    ]);

    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          top: false, // the clip reaches the top
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // The clip takes whatever height the words and the offer leave. With large text the words scroll.
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final clip = (c.maxHeight - (small ? 88 : 128) * scale * scale).clamp(120.0, double.infinity);
                  return SingleChildScrollView(
                    padding: EdgeInsets.zero,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SizedBox(height: clip, child: PreviewClip(w: w, close: close, stillAt: stillAt)),
                      SizedBox(height: small ? 4 : 16),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: words),
                    ]),
                  );
                },
              ),
            ),
            Padding(padding: EdgeInsets.fromLTRB(24, 0, 24, small ? 12 : 24), child: offer),
          ]),
        ),
      ),
    );
  }
}
