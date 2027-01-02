import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/daily_cards.dart';
import '../../core/state/providers.dart';
import '../../core/theme/daily_style.dart';
import '../../core/theme/tokens.dart';
import 'today_focus.dart';
import 'today_style.dart';
import 'window_clock.dart' show nowProvider;

/// "For today": one thing per card, swiped sideways, with the next one peeking in. Read only: nothing here is a button.
class ForTodayRow extends ConsumerStatefulWidget {
  const ForTodayRow({super.key, required this.cards, required this.lang});
  final List<DailyCard> cards;
  final String lang;

  @override
  ConsumerState<ForTodayRow> createState() => _ForTodayRowState();
}

class _ForTodayRowState extends ConsumerState<ForTodayRow> {
  static const _gap = 10.0;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {}); // the good time moves on with the clock, as "Best time today" does
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(nowProvider)();
    final cards = cardsAt(widget.cards, now, now);
    final lang = widget.lang;
    final s = ref.watch(settingsProvider).s;
    // With large text the picture goes above the words, so that they keep the card's width.
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Column(
      key: const ValueKey('for-today'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(s.forToday, style: TodayType.title)),
        const SizedBox(height: Gap.s),
        LayoutBuilder(builder: (context, box) {
          final width = cards.length == 1 ? box.maxWidth : box.maxWidth * .86;
          return NotificationListener<ScrollUpdateNotification>(
            key: const ValueKey('for-today-scroll'),
            onNotification: (n) {
              final seen = ref.read(dailyCardsSwipedProvider);
              if (n.dragDetails != null && !seen.done) {
                seen.done = true;
                ref.read(analyticsProvider).event(AnalyticsEvent.dailyCardsSwiped);
              }
              return false;
            },
            child: SingleChildScrollView(
              // Flutter keeps the first physics it was given, so a new width needs a new scroll view to snap right.
              key: ValueKey(width),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none, // the next card shows up to the screen's edge
              physics: _CardSnap(width + _gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, c) in cards.indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      SizedBox(width: width, child: TodayAnchor(names: {c.kind}, child: _Card(key: ValueKey('daily-${c.kind}'), card: c, lang: lang, large: large))),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({super.key, required this.card, required this.lang, required this.large});
  final DailyCard card;
  final String lang;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final look = dailyIcons[card.kind];
    final picture = Container(
      key: ValueKey('daily-swatch-${card.kind}'),
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: look == null ? wearColours[card.swatch] ?? Night.surfaceRaised : look.$2.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(16),
        border: look == null
            ? Border.all(
                color: card.swatch == 'white'
                    ? const Color(0xFF6B6890)
                    : swatchEdge,
                width: card.swatch == 'white' ? 1.5 : 1,
              )
            : null,
      ),
      child: look == null ? null : Icon(look.$1, color: look.$2, size: 25),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(card.title.of(lang), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, height: 1.35, color: Night.text)),
        const SizedBox(height: 2),
        Text(card.note.of(lang), style: TodayType.caption),
      ],
    );
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20)),
        child: large
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [picture, const SizedBox(height: 12), words])
            : Row(children: [picture, const SizedBox(width: 14), Expanded(child: words)]),
      ),
    );
  }
}

/// Comes to rest with a card at the start, like pages of [step] width.
class _CardSnap extends ScrollPhysics {
  const _CardSnap(this.step, {super.parent});
  final double step;

  @override
  _CardSnap applyTo(ScrollPhysics? ancestor) => _CardSnap(step, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) || (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var page = position.pixels / step;
    if (velocity < -tolerance.velocity) page -= .5;
    if (velocity > tolerance.velocity) page += .5;
    final target = (page.roundToDouble() * step).clamp(position.minScrollExtent, position.maxScrollExtent);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tolerance);
  }

  @override
  bool get allowImplicitScrolling => false;
}
