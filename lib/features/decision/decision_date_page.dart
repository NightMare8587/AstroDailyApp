import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../calendar/date_check_page.dart';
import '../calendar/muhurta_labels.dart' show formatMuhurtaDate;
import '../today/today_style.dart';
import '../today/window_clock.dart' show nowProvider;
import 'decision_button.dart';

typedef PlannedDate = ({DateTime date, String task});

/// The day someone is thinking of and what it is for, the same two things the date check asks. Returned to the page
/// that opened this one.
class DecisionDatePage extends ConsumerStatefulWidget {
  const DecisionDatePage({super.key});

  @override
  ConsumerState<DecisionDatePage> createState() => _DecisionDatePageState();
}

class _DecisionDatePageState extends ConsumerState<DecisionDatePage> {
  String? _task;
  DateTime? _date;

  Future<void> _pick() async {
    final n = ref.read(nowProvider)();
    final today = DateTime(n.year, n.month, n.day);
    final d = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: Night.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => DateSheet(today: today, selected: _date ?? today),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final task = _task, date = _date;
    return StarryScaffold(
      title: Text(s.decDate),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: ListView(children: [
              Text(s.dcPlanning, style: TodayType.title),
              const SizedBox(height: Gap.m),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final id in dateCheckTasks)
                  ChoiceChip(
                    key: ValueKey('plan-$id'),
                    label: Text(dateCheckTaskName(s, id)),
                    selected: id == task,
                    showCheckmark: false,
                    backgroundColor: Night.surface,
                    selectedColor: Night.text,
                    side: const BorderSide(color: Night.line),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
                    labelStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: id == task ? Night.night950 : Night.text),
                    onSelected: (_) => setState(() => _task = id),
                  ),
              ]),
              const SizedBox(height: Gap.l),
              Text(s.dcWhich, style: TodayType.title),
              const SizedBox(height: Gap.m),
              Material(
                color: Night.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: date == null ? Night.line : Night.teal),
                ),
                child: ListTile(
                  key: const ValueKey('plan-date'),
                  onTap: _pick,
                  leading: const Icon(Icons.event_rounded, color: Night.cyan),
                  title: Text(
                    date == null ? s.pickDate : formatMuhurtaDate('EEEE, d MMMM y', date, settings.lang),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: date == null ? Night.muted : Night.text),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Night.muted),
                ),
              ),
            ]),
          ),
          DecisionButton(
            key: const ValueKey('plan-done'),
            label: s.decGetAnswer,
            onTap: task == null || date == null ? null : () => Navigator.of(context).pop<PlannedDate>((date: date, task: task)),
          ),
        ]),
      ),
    );
  }
}
