import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/api_client.dart';
import '../../core/api/decision.dart';
import '../../core/api/models.dart';
import '../../core/state/decision.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../auth/birth_details_page.dart';
import 'account_button.dart';
import 'decision_button.dart';
import 'decision_date_page.dart';
import 'mind_parts.dart';
import 'mind_tiles.dart';
import 'mind_write.dart';

enum _Step { pick, love, write, confirm }

/// Screen 1 behind the hard paywall: what is on the person's mind. Love asks which kind (only someone in mind needs
/// another person's birth details), "Something else" is typed and confirmed; then the server writes the answer.
class DecisionScreen extends ConsumerStatefulWidget {
  const DecisionScreen({super.key, required this.onAsking});
  final VoidCallback onAsking; // the answer that comes next is new, so it arrives message by message

  @override
  ConsumerState<DecisionScreen> createState() => _DecisionScreenState();
}

class _DecisionScreenState extends ConsumerState<DecisionScreen> {
  var _step = _Step.pick;
  String? _choice; // a tile that needs nothing more
  String? _love; // marriage | single | trouble
  final _text = TextEditingController();
  TopicGuess? _guess;
  BirthProfile? _partner; // already saved: a failed request must not ask for the details again
  bool _busy = false;
  bool _failed = false;
  bool _unreached = false; // the typed question did not get an answer from the server

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).event(AnalyticsEvent.decisionView);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _go(_Step step) => setState(() {
        _step = step;
        _failed = false;
        _unreached = false;
      });

  void _back() {
    if (_busy) return;
    _go(_step == _Step.confirm ? _Step.write : _Step.pick);
  }

  void _tile(String id) {
    _choice = null;
    _partner = null;
    switch (id) {
      case 'love':
        _go(_Step.love);
      case 'other':
        _go(_Step.write);
      default:
        setState(() {
          _choice = id;
          _failed = false;
        });
    }
  }

  /// The person has committed to a choice: counted here, before any page it opens, once per attempt.
  void _commit(String choice) => ref.read(analyticsProvider).event(AnalyticsEvent.decisionChoice, {'choice': choice});

  Future<void> _loveNext() async {
    final choice = _love!;
    _commit(choice);
    if (choice == 'marriage' && _partner == null) {
      final s = ref.read(settingsProvider).s;
      _partner = await Navigator.of(context).push<BirthProfile>(
        MaterialPageRoute(builder: (_) => BirthDetailsPage(other: true, saveLabel: s.decGetAnswer)),
      );
      if (_partner == null || !mounted) return;
    }
    await _ask(choice, partnerProfileId: choice == 'marriage' ? _partner!.id : null);
  }

  Future<void> _date() async {
    _commit('date');
    final planned = await Navigator.of(context).push<PlannedDate>(MaterialPageRoute(builder: (_) => const DecisionDatePage()));
    if (planned == null || !mounted) return;
    await _ask('date', date: planned.date, task: planned.task);
  }

  Future<void> _ask(String choice, {String? partnerProfileId, DateTime? date, String? task, String? topic}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    widget.onAsking();
    try {
      await ref.read(decisionProvider.notifier).ask(choice: choice, partnerProfileId: partnerProfileId, date: date, task: task, topic: topic);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _understand() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    final settings = ref.read(settingsProvider);
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _unreached = false;
    });
    TopicGuess? guess;
    try {
      guess = await ref.read(apiClientProvider).understandDecision(text, settings.lang);
    } catch (e) {
      if (!mounted) return;
      // Already answered (on another phone, say): show that answer.
      if (e is ApiException && e.status == 409) ref.invalidate(decisionProvider);
    }
    if (!mounted) return;
    // Without the server's word on exactly these words there is no chart answer: it is the server that sees a crisis
    // message and replies with the helpline.
    if (guess == null || _text.text.trim() != text) {
      setState(() {
        _busy = false;
        _unreached = true;
      });
      return;
    }
    setState(() {
      _busy = false;
      _guess = guess;
    });
    _go(_Step.confirm);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final tiles = mindTiles(s);
    Widget chip(String id) {
      final t = tiles.firstWhere((t) => t.id == id);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: MindChip(key: const ValueKey('mind-change'), icon: t.icon, color: t.color, label: t.title, change: s.decChange, onTap: _busy ? null : () => _go(_Step.pick)),
          ),
        ),
        const AccountButton(),
      ]);
    }

    const avatar = Stack(children: [
      Center(child: DhruvAvatar(size: 76)),
      Positioned(top: 0, right: 0, child: AccountButton()),
    ]);

    final List<Widget> body;
    final Widget button;
    switch (_step) {
      case _Step.pick:
        body = [
          avatar,
          const SizedBox(height: 12),
          Text(s.decTitle, key: const ValueKey('decision-title'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, height: 1.25, fontWeight: FontWeight.w800, color: Night.text)),
          const SizedBox(height: 6),
          Text(s.decSub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, color: Night.muted)),
          const SizedBox(height: 18),
          MindGrid(tiles: tiles, selected: _choice, onTap: _busy ? null : _tile),
          TextButton(
            key: const ValueKey('choice-date'),
            onPressed: _busy ? null : _date,
            child: Text(s.decDateLink, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted)),
          ),
        ];
        button = DecisionButton(
          key: const ValueKey('get-answer'),
          label: s.decGetAnswer,
          busy: _busy,
          onTap: _choice == null
              ? null
              : () {
                  if (_busy) return;
                  _commit(_choice!);
                  _ask(_choice!);
                },
        );
      case _Step.love:
        body = [
          chip('love'),
          const SizedBox(height: 22),
          Text(s.decLoveTitle, style: const TextStyle(fontSize: 22, height: 1.3, fontWeight: FontWeight.w800, color: Night.text)),
          const SizedBox(height: 14),
          for (final (id, title, line) in [
            ('marriage', s.decSomeone, s.decSomeoneLine),
            ('single', s.decSingle, s.decSingleLine),
            ('trouble', s.decTrouble, s.decTroubleLine),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: MindCard(
                key: ValueKey('love-$id'),
                selected: id == _love,
                onTap: _busy
                    ? null
                    : () => setState(() {
                          _love = id;
                          _failed = false;
                        }),
                child: SizedBox(width: double.infinity, child: MindWords(title, line, titleSize: 16)),
              ),
            ),
        ];
        button = DecisionButton(key: const ValueKey('get-answer'), label: s.decGetAnswer, busy: _busy, onTap: _love == null ? null : _loveNext);
      case _Step.write:
        body = [chip('other'), const SizedBox(height: 22), MindWrite(s: s, controller: _text, enabled: !_busy)];
        button = ListenableBuilder(
          listenable: _text,
          builder: (_, _) => DecisionButton(key: const ValueKey('mind-ask'), label: s.decAsk, busy: _busy, onTap: _text.text.trim().isEmpty ? null : _understand),
        );
      case _Step.confirm:
        final guess = _guess!;
        final change = TextButton(
          key: const ValueKey('mind-rewrite'),
          onPressed: _busy ? null : () => _go(_Step.write),
          child: Text(s.decRewrite, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Night.muted)),
        );
        body = [avatar, const SizedBox(height: 22), MindConfirm(asked: _text.text.trim(), line: guess.line)];
        // A crisis message gets its caring reply and no answer from the chart.
        button = guess.kind == 'crisis'
            ? change
            : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DecisionButton(
                  key: const ValueKey('mind-yes'),
                  label: s.decYes,
                  busy: _busy,
                  onTap: () {
                    if (_busy) return;
                    _commit('other');
                    _ask('other', topic: guess.topic);
                  },
                ),
                change,
              ]);
    }

    return PopScope<void>(
      canPop: _step == _Step.pick,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Night.night950,
        body: StarryBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: ValueKey(_step), // every step starts at its top
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
                  ),
                ),
                if (_failed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(s.decFailed, key: const ValueKey('decision-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.rose)),
                  ),
                if (_unreached)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(s.decUnreached, key: const ValueKey('mind-unreached'), textAlign: TextAlign.center, style: const TextStyle(color: Night.rose)),
                  ),
                const SizedBox(height: 8),
                button,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
