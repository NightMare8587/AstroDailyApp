import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../me/city_picker.dart';
import '../me/moon_sign_picker.dart';
import 'widgets.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    if (settings.rashi == null) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: MoonSignPicker(
            title: s.chooseMoonSign,
            help: s.moonSignHelp,
            lang: settings.lang,
            onPick: (r) => ref.read(settingsProvider.notifier).setRashi(r),
          ),
        ),
      );
    }

    if (settings.homePlace == null && !settings.cityAsked) {
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: CityPicker(
            onPicked: (p) => ref.read(settingsProvider.notifier).setHomePlace(p),
            onSkip: () => ref.read(settingsProvider.notifier).useDefaultCity(),
          ),
        ),
      );
    }

    final card = ref.watch(cardProvider);
    final offset = ref.watch(dayOffsetProvider);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async => ref.refresh(cardProvider.future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Row(children: [
              Expanded(child: Text(s.today, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22))),
              _Chips(offset: offset, today: s.today, tomorrow: s.tomorrow, onPick: (v) => ref.read(dayOffsetProvider.notifier).set(v)),
            ]),
            const SizedBox(height: 16),
            card.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 120), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => _ErrorBox(message: s.loadError, retry: s.retry, onRetry: () => ref.invalidate(cardProvider)),
              data: (c) => c == null ? const SizedBox.shrink() : _CardBody(card: c, lang: settings.lang, cityLabel: settings.homePlace?.label(settings.lang) ?? s.defaultCity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chips extends StatelessWidget {
  const _Chips({required this.offset, required this.today, required this.tomorrow, required this.onPick});
  final int offset;
  final String today;
  final String tomorrow;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, int v) {
      final on = offset == v;
      return GestureDetector(
        onTap: () => onPick(v),
        child: Container(
          margin: const EdgeInsets.only(left: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: on ? Colors.white : Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? Night.night950 : Night.text)),
        ),
      );
    }

    return Row(children: [chip(today, 0), chip(tomorrow, 1)]);
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message, required this.retry, required this.onRetry});
  final String message;
  final String retry;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 60),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: Night.line)),
      child: Column(children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        FilledButton(onPressed: onRetry, child: Text(retry)),
      ]),
    );
  }
}

class _CardBody extends StatelessWidget {
  const _CardBody({required this.card, required this.lang, required this.cityLabel});
  final DayCard card;
  final String lang;
  final String cityLabel;

  String _dateLine() {
    final d = DateTime.tryParse(card.date);
    if (d == null) return card.date;
    try {
      return DateFormat(lang == 'hi' ? 'EEEE, d MMMM' : 'EEEE, d MMM', lang == 'hi' ? 'hi' : 'en').format(d);
    } catch (_) {
      return card.date; // locale data missing: show the plain date rather than break the card
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings(lang);
    final sign = card.rashiName?.of(lang) ?? '';
    final best = card.best.isEmpty ? null : card.best.first;
    final avoid = card.rahuKaal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_dateLine(), style: const TextStyle(color: Night.muted, fontSize: 13)),
            const SizedBox(height: 4),
            Text(sign, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            _CityChip(label: cityLabel, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityPickerPage()))),
          ]),
        ),
        ScoreRing(score: card.score, label: s.outOf5),
      ]),
      const SizedBox(height: 18),
      AreaBars(areas: card.areas, lang: lang),
      const SizedBox(height: 14),
      SuggestionCard(title: s.suitsToday, color: Night.teal, items: card.dos),
      const SizedBox(height: 12),
      SuggestionCard(title: s.goEasyOn, color: Night.gold, items: card.donts),
      if (best != null || avoid != null) ...[
        const SizedBox(height: 12),
        Row(children: [
          if (best != null) Expanded(child: TimeTile(caption: s.goodTime, window: best, color: Night.teal)),
          if (best != null && avoid != null) const SizedBox(width: 10),
          if (avoid != null) Expanded(child: TimeTile(caption: s.goEasyTime, window: avoid, color: Night.rose)),
        ]),
      ],
      const SizedBox(height: 12),
      PanchangRow(p: card.panchang, s: s),
      const SizedBox(height: 16),
      if (lang == 'hi' && !card.translated)
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(s.englishWording, style: const TextStyle(color: Night.muted, fontSize: 11.5))),
      Text(card.disclaimer.of(lang), style: const TextStyle(color: Night.muted, fontSize: 11.5, height: 1.5)),
    ]);
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('city-chip'),
      borderRadius: BorderRadius.circular(99),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.place_outlined, size: 14, color: Night.cyan),
          const SizedBox(width: 4),
          Flexible(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.expand_more_rounded, size: 16, color: Night.muted),
        ]),
      ),
    );
  }
}
