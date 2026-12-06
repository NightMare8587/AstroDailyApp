import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/api_client.dart';
import '../../core/api/chat.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/billing.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../ask/ask_screen.dart';
import '../premium/lock_card.dart';
import 'muhurta_page.dart' show ratingColor;

/// The activities, in the order shown. The first few are free; the server decides (a free account gets status 402 for
/// the rest), this list only draws the lock.
const dateCheckTasks = ['travel', 'celebration', 'job', 'marriage', 'business', 'vehicle', 'housewarming', 'property', 'study'];
const _freeTasks = {'travel', 'celebration', 'job'};

String dateCheckTaskName(Strings s, String id) => switch (id) {
      'travel' => s.taskTravel,
      'celebration' => s.taskCelebration,
      'job' => s.taskJob,
      'marriage' => s.taskMarriage,
      'business' => s.taskBusiness,
      'vehicle' => s.taskVehicle,
      'housewarming' => s.taskHousewarming,
      'property' => s.taskProperty,
      _ => s.taskStudy,
    };

String _verdict(Strings s, String rating) => switch (rating) {
      'best' => s.dcBest,
      'good' => s.dcGood,
      'okay' => s.dcOkay,
      _ => s.dcAvoid,
    };

/// "Is this date good for…?": pick what you plan and a date, get a verdict. A free account sees the verdict and its main
/// reason for a few activities; the other activities, the best times, every reason and better days are Premium.
class DateCheckPage extends ConsumerStatefulWidget {
  const DateCheckPage({super.key, this.now});
  final DateTime? now; // tests set the clock

  @override
  ConsumerState<DateCheckPage> createState() => _DateCheckPageState();
}

class _DateCheckPageState extends ConsumerState<DateCheckPage> {
  String _task = dateCheckTasks.first;
  late DateTime _date;
  late final DateTime _today;

  @override
  void initState() {
    super.initState();
    final n = widget.now ?? DateTime.now();
    _today = DateTime(n.year, n.month, n.day);
    _date = _today;
  }

  String _fmt(DateTime d, String lang, [String pattern = 'EEEE, d MMMM y']) {
    try {
      return DateFormat(pattern, lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return '${d.day}/${d.month}/${d.year}';
    }
  }

  Future<void> _pick() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: _today, lastDate: _today.add(const Duration(days: 365)));
    if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day));
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final premium = ref.watch(isPremiumProvider) == true;
    final locked = !premium && !_freeTasks.contains(_task);

    Widget chip(String id) {
      final lockedHere = !premium && !_freeTasks.contains(id);
      return ChoiceChip(
        key: ValueKey('dc-task-$id'),
        selected: _task == id,
        onSelected: (_) => setState(() => _task = id),
        avatar: lockedHere ? const Icon(Icons.lock_outline_rounded, size: 15, color: Night.gold) : null,
        label: Text(dateCheckTaskName(s, id)),
      );
    }

    return StarryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(s.dcTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        body: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            Text(s.dcPlanning.toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 1.1, color: Night.muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final id in dateCheckTasks) chip(id)]),
            const SizedBox(height: 22),
            Text(s.dcWhich.toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 1.1, color: Night.muted, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('dc-date'),
              onPressed: _pick,
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(_fmt(_date, lang)),
              style: OutlinedButton.styleFrom(foregroundColor: Night.text, side: const BorderSide(color: Night.line), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            ),
            const SizedBox(height: 22),
            if (locked)
              LockCard(key: const ValueKey('dc-task-locked'), title: dateCheckTaskName(s, _task), line: s.dcTaskLocked)
            else
              _Result(task: _task, date: _date, fmt: _fmt, onPickDate: (d) => setState(() => _date = d)),
          ]),
        ),
      ),
    );
  }
}

class _Result extends ConsumerWidget {
  const _Result({required this.task, required this.date, required this.fmt, required this.onPickDate});
  final String task;
  final DateTime date;
  final String Function(DateTime, String, [String]) fmt;
  final void Function(DateTime) onPickDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final res = ref.watch(dateCheckProvider((task, date)));
    return res.when(
      loading: () => const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(key: ValueKey('dc-loading')))),
      error: (e, _) => e is ApiException && e.status == 402
          ? LockCard(key: const ValueKey('dc-task-locked'), title: dateCheckTaskName(s, task), line: s.dcTaskLocked)
          : Column(children: [
              Text(s.loadError, key: const ValueKey('dc-error'), style: const TextStyle(color: Night.muted)),
              TextButton(onPressed: () => ref.invalidate(dateCheckProvider((task, date))), child: Text(s.retry)),
            ]),
      data: (c) {
        final color = ratingColor(c.rating);
        final name = switch (c.rating) { 'best' => s.rateBest, 'good' => s.rateGood, 'okay' => s.rateOkay, _ => s.rateAvoid };
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            key: const ValueKey('dc-verdict'),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: color.withValues(alpha: .6)), boxShadow: [BoxShadow(color: color.withValues(alpha: .18), blurRadius: 24)]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 12, height: 12, decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
                const SizedBox(width: 10),
                Text(name, key: const ValueKey('dc-rating'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
              ]),
              const SizedBox(height: 8),
              Text(_verdict(s, c.rating), style: const TextStyle(fontSize: 15.5, height: 1.4)),
              if (c.reason != null) ...[
                const SizedBox(height: 10),
                Text(c.reason!.of(lang), key: const ValueKey('dc-reason'), style: const TextStyle(color: Night.muted, height: 1.4)),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          if (!c.full)
            LockCard(key: const ValueKey('dc-full-locked'), title: s.dcFullTitle, line: s.dcFullLine)
          else ...[
            if (c.windows.isNotEmpty) ...[
              _Heading(s.dcTimes),
              for (final w in c.windows)
                Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(w.range, key: const ValueKey('dc-window'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Night.teal))),
              const SizedBox(height: 10),
            ],
            if (c.reasons.isNotEmpty) ...[
              _Heading(s.dcWhy),
              for (final r in c.reasons) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('•  ${r.of(lang)}', style: const TextStyle(height: 1.4))),
              if (c.taraApplied) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.dcTara, style: const TextStyle(color: Night.muted, fontSize: 13))),
              const SizedBox(height: 10),
            ],
            if (c.better.isNotEmpty) ...[
              _Heading(s.dcBetter),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in c.better)
                  ActionChip(
                    key: ValueKey('dc-better-${b.date.month}-${b.date.day}'),
                    avatar: Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: ratingColor(b.rating))),
                    label: Text(fmt(b.date, lang, 'EEE d MMM')),
                    onPressed: () => onPickDate(b.date),
                  ),
              ]),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 4),
          AskAboutButton(
            topic: AskTopic(
              source: 'datecheck',
              label: '${dateCheckTaskName(Strings('en'), task)}, ${fmt(date, 'en', 'd MMM y')}',
              note: 'Planning ${dateCheckTaskName(Strings('en'), task).toLowerCase()} on ${fmt(date, 'en', 'EEEE d MMMM y')}. AstroDaily rates it ${c.rating}.${c.reason == null ? '' : ' Main reason: ${c.reason!.en}.'}',
              starters: s.askStarters('datecheck'),
            ),
          ),
          const SizedBox(height: 12),
          Text(s.dcNote, style: const TextStyle(color: Night.muted, fontSize: 11.5)),
        ]);
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text.toUpperCase(), style: const TextStyle(fontSize: 12, letterSpacing: 1.1, color: Night.muted, fontWeight: FontWeight.w700)),
      );
}
