import 'package:flutter/material.dart';

import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import 'clip.dart';
import 'words.dart';

/// PREVIEW ONLY. The build 26 paywall: the trial clip, one title, one line under it, one button and one quiet line
/// about money. The only difference between the two kinds of user is the offer: [trial] or a plain subscription.
typedef Headline = ({String Function(W w) title, String Function(W w) sub});

const _action = Color(0xFF6446E6); // the middle of the app's deep glow, flat: white on it is 5.4 : 1
final _soft = Night.text.withValues(alpha: .78);

class PreviewPaywall extends StatelessWidget {
  const PreviewPaywall({
    super.key,
    required this.lang,
    required this.headline,
    required this.trial,
    required this.onClose,
    required this.onBuy,
    this.skip = true,
    this.stillAt = 3,
  });
  final String lang;
  final Headline headline;
  final bool trial; // came from an ad: 7 free days; organic: subscribe, no trial
  final bool skip; // the corner says "Skip"; otherwise it is a cross
  final double stillAt; // pictures only: which moment of the clip
  final VoidCallback onClose, onBuy;

  @override
  Widget build(BuildContext context) {
    final w = W(lang);
    final small = MediaQuery.sizeOf(context).height < 700;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;

    // The one way out, besides Back. A dark disc behind it keeps it readable on any frame of the clip.
    const disc = Color(0xB307061A);
    final close = skip
        ? TextButton(
            key: const ValueKey('paywall-close'),
            onPressed: onClose,
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor: disc,
              foregroundColor: Night.text,
              shape: const StadiumBorder(),
            ),
            child: Text(w.skip, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: Night.text.withValues(alpha: .86))),
          )
        : IconButton(
            key: const ValueKey('paywall-close'),
            tooltip: w.close,
            onPressed: onClose,
            style: IconButton.styleFrom(backgroundColor: disc, foregroundColor: Colors.white),
            icon: const Icon(Icons.close_rounded, size: 24),
          );

    final words = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(headline.title(w), style: const TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
      SizedBox(height: small ? 4 : 8),
      Text(headline.sub(w), key: const ValueKey('paywall-sub'), style: TextStyle(fontSize: 16, height: 1.4, color: _soft)),
    ]);

    // The button and what it costs, as one group. The two sentences share a line where there is room.
    final offer = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FilledButton(
        key: const ValueKey('buy'),
        onPressed: onBuy,
        style: FilledButton.styleFrom(backgroundColor: _action, minimumSize: const Size.fromHeight(54), shape: const StadiumBorder()),
        child: Text(trial ? w.startTrial : w.subscribe, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
      ),
      const SizedBox(height: 8),
      Wrap(key: const ValueKey('offer-line'), spacing: 4, children: [
        for (final part in [trial ? w.lineTrial : w.lineSubscribe, w.lineCancel])
          Text(part, style: TextStyle(fontSize: 15, height: 1.4, color: _soft)),
      ]),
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
