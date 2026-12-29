import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/analytics/analytics.dart';
import '../../core/api/models.dart';
import '../../core/state/decision.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../auth/birth_details_page.dart';
import 'account_button.dart';
import 'decision_date_page.dart';
import 'decision_button.dart';

/// Screen 1 behind the hard paywall: what the person is deciding. Marriage also asks for the other person's birth
/// details, a date for the day and what it is for; then the server writes the answer.
class DecisionScreen extends ConsumerStatefulWidget {
  const DecisionScreen({super.key, required this.onAsking});
  final VoidCallback onAsking; // the answer that comes next is new, so it arrives message by message

  @override
  ConsumerState<DecisionScreen> createState() => _DecisionScreenState();
}

class _DecisionScreenState extends ConsumerState<DecisionScreen> {
  String? _choice;
  BirthProfile? _partner; // already saved: a failed request must not ask for the details again
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    ref.read(analyticsProvider).event(AnalyticsEvent.decisionView);
  }

  void _select(String choice) => setState(() {
        _choice = choice;
        _partner = null;
        _failed = false;
      });

  Future<void> _next() async {
    final choice = _choice;
    if (choice == null || _busy) return;
    final s = ref.read(settingsProvider).s;
    ref.read(analyticsProvider).event(AnalyticsEvent.decisionChoice, {'choice': choice});
    PlannedDate? planned;
    if (choice == 'marriage' && _partner == null) {
      _partner = await Navigator.of(context).push<BirthProfile>(
        MaterialPageRoute(builder: (_) => BirthDetailsPage(other: true, saveLabel: s.decGetAnswer)),
      );
      if (_partner == null) return;
    }
    if (!mounted) return;
    if (choice == 'date') {
      planned = await Navigator.of(context).push<PlannedDate>(MaterialPageRoute(builder: (_) => const DecisionDatePage()));
      if (planned == null) return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    widget.onAsking();
    try {
      await ref.read(decisionProvider.notifier).ask(
            choice: choice,
            partnerProfileId: choice == 'marriage' ? _partner!.id : null,
            date: planned?.date,
            task: planned?.task,
          );
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    final choices = [
      ('marriage', s.decMarriage, s.decMarriageLine),
      ('job', s.decJob, s.decJobLine),
      ('money', s.decMoney, s.decMoneyLine),
      ('date', s.decDate, s.decDateLine),
    ];
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Stack(children: [
                          Center(child: DhruvAvatar(size: 88)),
                          Positioned(top: 0, right: 0, child: AccountButton()),
                        ]),
                        const SizedBox(height: 20),
                        Text(
                          s.decTitle,
                          key: const ValueKey('decision-title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Night.text),
                        ),
                        const SizedBox(height: 8),
                        Text(s.decSub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Night.muted)),
                        const SizedBox(height: 28),
                        for (final (id, title, line) in choices)
                          _Choice(
                            key: ValueKey('choice-$id'),
                            title: title,
                            line: line,
                            selected: id == _choice,
                            onTap: _busy ? null : () => _select(id),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_failed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(s.decFailed, key: const ValueKey('decision-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.rose)),
                  ),
                DecisionButton(key: const ValueKey('get-answer'), label: s.decGetAnswer, busy: _busy, onTap: _choice == null ? null : _next),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.title, required this.line, required this.selected, required this.onTap});
  final String title;
  final String line;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? Night.surfaceRaised : Night.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: selected ? Night.violet : Night.line, width: selected ? 2 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Night.text)),
                    const SizedBox(height: 4),
                    Text(line, style: const TextStyle(fontSize: 14, color: Night.muted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
