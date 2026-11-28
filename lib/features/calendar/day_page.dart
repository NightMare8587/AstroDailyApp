import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/calendar.dart';
import '../../core/api/models.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../today/today_screen.dart' show DayCardBody;

/// One day from the Calendar: its tithi and any special day, then the same card Today shows.
class DayPage extends ConsumerStatefulWidget {
  const DayPage({super.key, required this.day});
  final CalendarDay day;
  @override
  ConsumerState<DayPage> createState() => _DayPageState();
}

class _DayPageState extends ConsumerState<DayPage> {
  late Future<DayCard> _card = _load();

  Future<DayCard> _load() => ref.read(apiClientProvider).myCard(lang: ref.read(settingsProvider).lang, date: widget.day.date, placeId: ref.read(settingsProvider).homePlace?.id);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final d = widget.day;
    final tags = <String>[
      for (final f in d.festivals) f.of(lang),
      '${d.tithiName.of(lang)} · ${d.paksha == 'shukla' ? s.shukla : s.krishna}',
      if (d.moon == 'full') s.fullMoon,
      if (d.moon == 'new') s.newMoon,
      if (d.special != null && !(d.moon == 'full' && d.special == 'special_purnima')) s.special(d.special),
    ];
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
          Wrap(key: const ValueKey('day-tags'), spacing: 8, runSpacing: 8, children: [
            for (final t in tags)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                child: Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFCDBFFF))),
              ),
          ]),
          const SizedBox(height: 16),
          FutureBuilder<DayCard>(
            future: _card,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError || snap.data == null) {
                return Column(children: [
                  Text(s.loadError, key: const ValueKey('day-error')),
                  TextButton(key: const ValueKey('day-retry'), onPressed: () => setState(() => _card = _load()), child: Text(s.retry)),
                ]);
              }
              return DayCardBody(card: snap.data!, lang: lang, cityLabel: settings.homePlace?.label(lang) ?? s.defaultCity, personal: true, showHoroscopeText: false);
            },
          ),
        ]),
      ),
    );
  }
}
