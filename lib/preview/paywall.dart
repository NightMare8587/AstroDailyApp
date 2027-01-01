import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/i18n/strings.dart';
import '../core/theme/starry_background.dart';
import '../core/theme/tokens.dart';
import '../features/ask/dhruv_avatar.dart';
import 'clip.dart';
import 'words.dart';

/// PREVIEW ONLY. The build 26 paywall in three layouts: A quiet, B with a piece of the app on top, C the trial story.
///
/// The rules it keeps: one message, one solid button, only the title and that button in bold, three sizes (24, 16 and
/// 13 for small print), one left edge, and every fact about money said once.
///
/// chat (B2) is B again: the real chat or the locked best time on top, with the room shared out around it.
/// Every box, button and line of text starts and ends on the same two edges, 24 from the sides.
///
/// video is the owner's choice (1 January): the trial clip on top, then the title and the offer.
///
/// one is video with one offer at a time (the owner's rule: fewer choices where Premium is sold): the monthly one,
/// with the yearly one behind a small link by the price.
enum PaywallLayout { quiet, product, story, chat, video, one }

typedef Headline = ({String Function(W w) title, String Function(W w) sub});

const _action = Color(0xFF6446E6); // the middle of the app's deep glow, flat: white on it is 5.4 : 1
final _soft = Night.text.withValues(alpha: .78);
const _body = TextStyle(fontSize: 16, height: 1.4, fontWeight: FontWeight.w400, color: Night.text);
const _medium = TextStyle(fontSize: 16, height: 1.4, fontWeight: FontWeight.w500, color: Night.text);

class PreviewPaywall extends StatelessWidget {
  const PreviewPaywall({
    super.key,
    required this.lang,
    required this.headline,
    required this.yearly,
    required this.onPlan,
    required this.onClose,
    required this.onBuy,
    this.layout = PaywallLayout.one,
    this.stillAt = 3,
    this.source = '',
    this.optional = false,
  });
  final String lang, source;
  /// The open version: says in the small print that the app can be used without paying (Google Play's rule).
  final bool optional;
  final Headline headline;
  final PaywallLayout layout;
  final double stillAt; // pictures only: which moment of the clip
  final bool yearly;
  final ValueChanged<bool> onPlan;
  final VoidCallback onClose, onBuy;

  @override
  Widget build(BuildContext context) {
    final w = W(lang);
    final small = MediaQuery.sizeOf(context).height < 700;
    final story = layout == PaywallLayout.story;
    final title = story ? (yearly ? w.headYearPlan : w.headTrial) : headline.title(w);
    final sub = story ? (yearly ? w.noTrialYearly : w.subTrial) : headline.sub(w);
    final gap = small ? 12.0 : 24.0;

    final chat = layout == PaywallLayout.chat;
    final one = layout == PaywallLayout.one;
    final video = layout == PaywallLayout.video || one;
    Widget inset(Widget child) => child;

    final close = IconButton(
      key: const ValueKey('paywall-close'),
      tooltip: w.close,
      onPressed: onClose,
      // Over the clip it has a dark disc, so the white cross can be read on any frame.
      style: layout == PaywallLayout.video || layout == PaywallLayout.one
          ? IconButton.styleFrom(backgroundColor: const Color(0xB307061A), foregroundColor: Colors.white)
          : IconButton.styleFrom(foregroundColor: _soft),
      icon: const Icon(Icons.close_rounded, size: 24),
    );
    final heading = inset(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
      const SizedBox(height: 8),
      Text(sub, style: _body.copyWith(color: _soft)),
    ]));

    final top = <Widget>[
      if (layout == PaywallLayout.product) ...[
        inset(source == 'best_time' ? _BestTimePiece(w) : _DhruvPiece(w, small: small)),
        SizedBox(height: gap),
      ],
      heading,
      if (layout == PaywallLayout.quiet) ...[
        SizedBox(height: gap),
        for (final b in w.benefitsFor(source)) inset(Padding(padding: EdgeInsets.only(bottom: small ? 0 : 8), child: Text(b, style: _body))),
      ],
      if (story) ...[
        SizedBox(height: small ? 16 : 40),
        // The dots hang in the margin, so the step words keep the page's left edge.
        Column(
          children: yearly
              ? [_Step(w.today, w.stepPayYear), _Step(dmy(yearlyRenews, lang), w.stepRenew, last: true)]
              : [_Step(w.today, w.stepOpens), _Step(dm(remindOn, lang), w.stepRemind), _Step(dm(chargeOn, lang), w.stepCharge, last: true)],
        ),
      ],
    ];

    final offer = <Widget>[
      SizedBox(height: small ? 8 : 16),
      if (one) ...[
        Text(yearly ? w.offerYearly : w.offerMonthly, key: const ValueKey('offer-line'), style: _body),
        Text(yearly ? w.paidToday : w.firstCharge, style: _body),
        // Beside the price, so that it never stacks with the free way out under the button.
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: ValueKey(yearly ? 'plan-monthly' : 'plan-yearly'),
            onPressed: () => onPlan(!yearly),
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(48, 48), foregroundColor: _soft),
            child: Text(yearly ? w.seeMonthly : w.seeYearly,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: _soft, decoration: TextDecoration.underline, decorationColor: _soft)),
          ),
        ),
      ] else if (story)
        Row(children: [
          Expanded(child: _Pick(key: const ValueKey('plan-monthly'), label: w.monthlyPrice, on: !yearly, onTap: () => onPlan(false))),
          const SizedBox(width: 8),
          Expanded(child: _Pick(key: const ValueKey('plan-yearly'), label: w.yearlyPrice, on: yearly, onTap: () => onPlan(true))),
        ])
      else ...[
        _PlanRow(key: const ValueKey('plan-monthly'), name: w.monthly, price: w.monthlyPrice, on: !yearly, onTap: () => onPlan(false), small: small),
        const SizedBox(height: 4),
        _PlanRow(key: const ValueKey('plan-yearly'), name: w.yearly, note: w.noTrial, price: w.yearlyPrice, on: yearly, onTap: () => onPlan(true), small: small),
        SizedBox(height: small ? 8 : 16),
        inset(Text(yearly ? w.paidToday : w.zeroToday, style: video ? _body : _medium)),
      ],
      SizedBox(height: one ? 0 : (small ? 8 : 12)),
      inset(FilledButton(
        key: const ValueKey('buy'),
        onPressed: onBuy,
        style: FilledButton.styleFrom(
          backgroundColor: _action,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
        ),
        child: Text(yearly ? w.payYear : w.startTrial, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
      )),
      // No way to "continue free" here: the cross at the top, and Back, are the way out.
      const SizedBox(height: 12),
      inset(Text(
        (optional ? '${w.optionalLine} ' : '') + (story ? (yearly ? w.smallTrialStoryYear : w.smallTrialStory) : (yearly ? w.smallYearly : w.smallMonthly)),
        key: const ValueKey('small-print'),
        style: TextStyle(fontSize: 13, height: 1.4, color: _soft),
      )),
    ];

    if (video) {
      // The clip reaches the top and both sides; it takes whatever height the words and the offer leave.
      final words = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(headline.title(w), style: const TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
        SizedBox(height: small ? 2 : 8),
        Text(headline.sub(w), key: const ValueKey('paywall-sub'), style: _body.copyWith(color: _soft)),
      ]);
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      return Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: SafeArea(
            top: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final clip = (c.maxHeight - (small ? 84 : 104) * scale * scale).clamp(120.0, double.infinity);
                    return SingleChildScrollView(
                      padding: EdgeInsets.zero,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        SizedBox(height: clip, child: PreviewClip(w: w, close: close, stillAt: stillAt)),
                        SizedBox(height: small ? 4 : 12),
                        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: words),
                      ]),
                    );
                  },
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, small ? 4 : 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: offer),
              ),
            ]),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          // The offer stays on the screen. With large text only the part above it scrolls.
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, small ? 8 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // The cross sits on the right edge: its button is wider than its drawing by 12 on each side.
              if (!chat) Align(alignment: Alignment.centerRight, child: Transform.translate(offset: const Offset(12, 0), child: close)),
              if (chat)
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: c.maxHeight),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (source == 'best_time')
                              _BestTimeCard2(w, close: close)
                            else
                              _Chat(w, small: small, close: close),
                            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              SizedBox(height: small ? 0 : 16),
                              heading,
                              SizedBox(height: small ? 0 : 12),
                              Text(w.alsoLine(source), style: _body.copyWith(color: _soft)),
                            ]),
                            const SizedBox(width: double.infinity),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
              // Centred in the room left over, so the screen has no hole in the middle.
              Expanded(
                child: Center(
                  child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: top)),
                ),
              ),
              SizedBox(height: small ? 0 : gap / 2),
              ...offer,
            ]),
          ),
        ),
      ),
    );
  }
}

/// One plan on one line. Only the picked one has a shape around it.
class _PlanRow extends StatelessWidget {
  const _PlanRow({super.key, required this.name, required this.price, required this.on, required this.onTap, required this.small, this.note});
  final String name, price;
  final String? note;
  final bool on, small;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: on,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: small ? 48 : 60),
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            decoration: BoxDecoration(
              color: on ? Night.surfaceRaised : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? Night.violet : Night.line, width: 1),
            ),
            child: Row(children: [
              Expanded(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: _body),
                  if (note != null) Text(note!, style: TextStyle(fontSize: 13, height: 1.35, color: _soft)),
                ]),
              ),
              Text(price, style: _medium),
              const SizedBox(width: 8),
              Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: on ? Night.violet : Night.muted),
            ]),
          ),
        ),
      );
}

/// The trial story's plan choice: two small halves of one line.
class _Pick extends StatelessWidget {
  const _Pick({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: on,
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              color: on ? Night.surfaceRaised : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? Night.violet : Night.line),
            ),
            child: Text(label, style: on ? _medium : _body.copyWith(color: _soft)),
          ),
        ),
      );
}

class _Step extends StatelessWidget {
  const _Step(this.when, this.what, {this.last = false});
  final String when, what;
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 24,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SizedBox(height: 6),
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Night.violet, shape: BoxShape.circle)),
              if (!last) Expanded(child: Container(width: 1.5, margin: const EdgeInsets.only(top: 8, left: 3.25), color: Night.violetGlow)),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(when, style: _medium),
                Text(what, style: _body.copyWith(color: _soft)),
              ]),
            ),
          ),
        ]),
      );
}

/// Layout B: Dhruv's answer, as the chat shows it. Sample words.
class _DhruvPiece extends StatelessWidget {
  const _DhruvPiece(this.w, {required this.small});
  final W w;
  final bool small;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            // Quiet on purpose: the title must be the first thing seen.
            decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(18)),
            child: Text(w.pieceQuestion, style: _body.copyWith(color: _soft)),
          ),
        ),
        SizedBox(height: small ? 6 : 8),
        // The negative margin keeps the words on the page's one left edge.
        Container(
          transform: Matrix4.translationValues(-12, 0, 0),
          margin: const EdgeInsets.only(right: 12),
          padding: EdgeInsets.fromLTRB(12, small ? 8 : 12, 12, small ? 8 : 12),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(w.pieceAnswer, style: _body.copyWith(color: _soft)))]),
        ),
      ]);
}

/// Layout B from the locked best time: today's card with the hours hidden.
class _BestTimePiece extends StatelessWidget {
  const _BestTimePiece(this.w);
  final W w;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(w.pieceBestTitle, style: _body.copyWith(color: _soft)),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.lock_outline_rounded, size: 20, color: Night.gold),
          const SizedBox(width: 8),
          Text('••:•• – ••:••', style: _medium.copyWith(fontSize: 24)),
        ]),
        const SizedBox(height: 8),
        Text(w.pieceRahu, style: _body),
      ]);
}

/// B2: the chat as the app shows it, with Dhruv's face. Sample words.
class _Chat extends StatelessWidget {
  const _Chat(this.w, {required this.small, required this.close});
  final W w;
  final bool small;
  final Widget close;

  @override
  Widget build(BuildContext context) {
    final s = Strings(w.lang);
    const said = TextStyle(fontSize: 16, height: 1.4, fontWeight: FontWeight.w400, color: Night.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        DhruvAvatar(size: small ? 36 : 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.dhruv, style: _medium),
            Text(s.dhruvSubtitle, style: TextStyle(fontSize: 13, height: 1.35, color: _soft)),
          ]),
        ),
        Transform.translate(offset: const Offset(12, 0), child: close),
      ]),
      SizedBox(height: small ? 2 : 20),
      Align(
        alignment: Alignment.centerRight,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: small ? 6 : 8),
          decoration: BoxDecoration(color: Night.violetGlow, borderRadius: BorderRadius.circular(16)),
          child: Text(w.pieceQuestion, style: said),
        ),
      ),
      SizedBox(height: small ? 4 : 8),
      Container(
        margin: EdgeInsets.only(right: small ? 0 : 24),
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: small ? 6 : 12),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
        child: Text(w.pieceAnswer, style: said),
      ),
    ]);
  }
}

/// B2 from a tap on the locked best time: today's card, hours hidden.
class _BestTimeCard2 extends StatelessWidget {
  const _BestTimeCard2(this.w, {required this.close});
  final W w;
  final Widget close;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(alignment: Alignment.centerRight, child: Transform.translate(offset: const Offset(12, 0), child: close)),
        const SizedBox(height: 8),
        Container(
          padding: EdgeInsets.all(MediaQuery.sizeOf(context).height < 700 ? 12 : 16),
          decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Night.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.pieceBestTitle, style: _medium),
            Text(DateFormat('EEEE, d MMMM', w.lang).format(trialStart), style: TextStyle(fontSize: 13, height: 1.35, color: _soft)),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.lock_outline_rounded, size: 24, color: Night.gold),
              const SizedBox(width: 12),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('••:•• – ••:••', style: _medium.copyWith(fontSize: 24, letterSpacing: 2)))),
            ]),
            const SizedBox(height: 8),
            Text(w.pieceRahu, style: _body.copyWith(color: _soft)),
          ]),
        ),
      ]);
}
