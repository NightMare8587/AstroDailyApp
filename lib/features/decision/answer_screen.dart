import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/decision.dart';
import '../../core/api/muhurta.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/state/decision.dart';
import '../../core/state/auth.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../calendar/date_check_page.dart' show dateCheckTaskName;
import '../calendar/muhurta_labels.dart';

/// The question, Dhruv's three messages and the When card. With [arriving] they come one at a time, like a chat.
class AnswerView extends ConsumerStatefulWidget {
  const AnswerView({super.key, required this.answer, required this.locked, this.arriving = false, this.onLockedTap, this.footer, this.scrollFooter = false, this.openStart = false});
  final bool openStart;
  final DecisionAnswer answer;
  final bool locked;
  final bool arriving;
  final VoidCallback? onLockedTap;
  final bool scrollFooter;
  final Widget? footer; // shown once everything has arrived

  @override
  ConsumerState<AnswerView> createState() => _AnswerViewState();
}

class _AnswerViewState extends ConsumerState<AnswerView> {
  late final int _all = widget.answer.messages.length + 1; // and the When card
  late int _shown = widget.arriving ? 0 : _all;
  Timer? _timer;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (_shown < _all) {
      _next();
    } else {
      _report();
    }
  }

  void _report() =>
      ref.read(analyticsProvider).event(AnalyticsEvent.decisionAnswer, {'choice': widget.answer.choice, 'first': widget.arriving ? 1 : 0});

  /// Longer messages take longer to "type".
  void _next() {
    final lang = ref.read(settingsProvider).lang;
    final read = _shown == 0 ? 0 : widget.answer.messages[_shown - 1].of(lang).length * 18;
    _timer = Timer(Duration(milliseconds: 900 + read), () {
      setState(() => _shown++);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      });
      if (_shown < _all) {
        _next();
      } else {
        _report();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final lang = settings.lang;
    final answer = widget.answer;
    final items = [
      for (final m in answer.messages) _Bubble(child: Text(m.of(lang), style: const TextStyle(fontSize: 15.5, height: 1.45, color: Night.text))),
      if (widget.locked)
        _LockedWhen(label: settings.s.decWhen, line: answer.whenLine.of(lang), onTap: widget.onLockedTap)
      else
        _Dates(answer: answer, openStart: widget.openStart),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: CustomScrollView(controller: _scroll, slivers: [
          SliverList.list(children: [
            _Question(answer.question.of(lang)),
            const SizedBox(height: 16),
            for (final item in items.take(_shown)) widget.arriving ? _Incoming(child: item) : Align(alignment: Alignment.centerLeft, child: item),
            if (_shown < _all) const _Incoming(child: _Bubble(child: _Typing())),
          ]),
          if (widget.scrollFooter && _shown == _all)
            if (widget.footer case final footer?)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(alignment: Alignment.bottomCenter, child: footer),
              ),
        ]),
      ),
      if (!widget.scrollFooter)
        if (widget.footer case final footer?) Visibility.maintain(visible: _shown == _all, child: footer),
    ]);
  }
}

/// Dhruv's name above the chat.
class DhruvHeader extends ConsumerWidget {
  const DhruvHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    return Row(children: [
      const DhruvAvatar(size: 48),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.dhruv, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Night.text)),
          Text(s.dhruvSubtitle, style: const TextStyle(fontSize: 13, color: Night.muted)),
        ]),
      ),
    ]);
  }
}

/// The same answer opened again from the Me tab, with its dates.
class AnswerPage extends ConsumerWidget {
  const AnswerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final answer = ref.watch(decisionProvider).value?.answer;
    return StarryScaffold(
      title: Text(ref.watch(settingsProvider).s.decYourAnswer),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: answer == null ? const SizedBox.shrink() : AnswerView(answer: answer, locked: false, openStart: ref.watch(authProvider).user?.openStart == true),
      ),
    );
  }
}

/// A left-side message that slides up as it arrives.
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
  Widget build(BuildContext context) => AnimatedBuilder(
        key: const ValueKey('answer-typing'),
        animation: _controller,
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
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
        ]),
      );
}

class _Question extends StatelessWidget {
  const _Question(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          key: const ValueKey('answer-question'),
          margin: const EdgeInsets.only(left: 36),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(color: Night.chatMine, borderRadius: BorderRadius.circular(22)),
          child: Text(text, style: const TextStyle(fontSize: 15, color: Colors.white)),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.child, this.highlight = false, this.onTap});
  final Widget child;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const corners = BorderRadius.only(
      topLeft: Radius.circular(6),
      topRight: Radius.circular(22),
      bottomLeft: Radius.circular(22),
      bottomRight: Radius.circular(22),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 36),
      child: Material(
        color: Night.surface,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: highlight ? Night.violet : Night.line, width: highlight ? 2 : 1),
        ),
        child: InkWell(borderRadius: corners, onTap: onTap, child: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    );
  }
}

class _WhenLabel extends StatelessWidget {
  const _WhenLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: Night.cyan),
      );
}

/// The grey bars are only a drawing: a locked phone is never sent the dates.
class _LockedWhen extends StatelessWidget {
  const _LockedWhen({required this.label, required this.line, required this.onTap});
  final String label;
  final String line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _Bubble(
        key: const ValueKey('when-locked'),
        highlight: true,
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            _WhenLabel(label),
            const Icon(Icons.lock_outline, size: 20, color: Night.gold),
          ]),
          const SizedBox(height: 8),
          Text(line, style: const TextStyle(fontSize: 16, color: Night.text)),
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
        ]),
      );
}

/// The When card once paid for: the real days and their times.
class _Dates extends ConsumerWidget {
  const _Dates({required this.answer, required this.openStart});
  final bool openStart;
  final DecisionAnswer answer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final when = answer.when;
    const heading = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Night.muted);
    final Widget body;
    if (openStart && when == null) {
      body = const SizedBox.shrink();
    } else if (when == null) {
      body = ref.watch(decisionProvider).isLoading
          ? const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.decFailed, style: const TextStyle(color: Night.muted)),
              TextButton(key: const ValueKey('dates-retry'), onPressed: () => ref.invalidate(decisionProvider), child: Text(s.retry)),
            ]);
    } else {
      final day = when.day;
      body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (day != null) ...[
          _DayLine(day, s, settings.lang),
          if (day.isAvoid && day.avoid.isNotEmpty) Text(day.avoid.first.of(settings.lang), style: const TextStyle(fontSize: 14, height: 1.4, color: Night.muted)),
        ],
        for (final g in when.groups)
          if (g.days.isNotEmpty || day == null) ...[
            Padding(
              padding: EdgeInsets.only(top: g == when.groups.first && day == null ? 0 : 14, bottom: 6),
              child: Text(day == null ? dateCheckTaskName(s, g.task) : s.dcBetter, style: heading),
            ),
            if (g.days.isEmpty) Text(s.decNoDates, style: const TextStyle(fontSize: 15, color: Night.text)),
            for (final d in g.days) _DayLine(d, s, settings.lang),
          ],
      ]);
    }
    return _Bubble(
      key: const ValueKey('when-dates'),
      highlight: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _WhenLabel(s.decWhen),
        const SizedBox(height: 8),
        Text(answer.whenLine.of(settings.lang), style: const TextStyle(fontSize: 16, color: Night.text)),
        const SizedBox(height: 14),
        body,
        if (openStart && answer.moreDates > 0)
          Text(s.moreGoodDates(answer.moreDates), style: const TextStyle(color: Night.muted, fontSize: 13)),
      ]),
    );
  }
}

class _DayLine extends StatelessWidget {
  const _DayLine(this.day, this.s, this.lang);
  final MuhurtaDay day;
  final Strings s;
  final String lang;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(
                formatMuhurtaDate('EEE, d MMM y', day.date, lang),
                key: ValueKey('date-${day.date.year}-${day.date.month}-${day.date.day}'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Night.text),
              ),
            ),
            Text(muhurtaRatingName(s, day.rating), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ratingColor(day.rating))),
          ]),
          if (day.windows.isNotEmpty)
            Text(day.windows.map((w) => w.range).join(', '), style: const TextStyle(fontSize: 14, height: 1.4, color: Night.teal)),
        ]),
      );
}
