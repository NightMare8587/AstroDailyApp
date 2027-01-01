import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/api/kundli.dart';
import '../../core/i18n/strings.dart';
import '../../core/i18n/open_start_strings.dart';
import '../../core/theme/planet_icon.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../premium/premium_hint.dart';
import 'chart_lock.dart' show isFreeAccount;

/// One main period: what it is like, and its nine sub-periods with what each is like.
class DashaPeriodPage extends ConsumerWidget {
  const DashaPeriodPage({super.key, required this.period, required this.lang, required this.s});
  final KPeriod period;
  final String lang;
  final Strings s;

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day);
  }

  bool _running(KPeriod p) => !_today.isBefore(p.start) && !_today.isAfter(p.end);

  String _date(DateTime d) {
    try {
      return DateFormat('d MMM y', lang).format(d);
    } catch (_) {
      return d.toIso8601String().substring(0, 10);
    }
  }

  double _progress(KPeriod p) {
    final total = p.end.difference(p.start).inHours;
    if (total <= 0) return 1;
    return (_today.difference(p.start).inHours / total).clamp(0.0, 1.0);
  }

  Widget _bar(double v) => ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: Stack(children: [
          Container(height: 6, color: Colors.white.withValues(alpha: .08)),
          FractionallySizedBox(widthFactor: v, child: Container(height: 6, decoration: const BoxDecoration(gradient: Night.glow))),
        ]),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final free = isFreeAccount(ref);
    final now = _running(period);
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text('${period.lord.of(lang)} · ${s.mahadasha}', key: const ValueKey('dasha-title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      body: StarryBackground(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
            Container(
              key: const ValueKey('dasha-header'),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Night.line),
                gradient: const RadialGradient(center: Alignment(-0.9, -0.9), radius: 1.4, colors: [Color(0x553A2B93), Night.surface]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  PlanetIcon(period.lord.en, size: 64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(period.lord.of(lang), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      Text('${_date(period.start)} – ${_date(period.end)}', style: const TextStyle(fontSize: 12.5, color: Night.muted)),
                    ]),
                  ),
                ]),
                if (now) ...[const SizedBox(height: 14), _bar(_progress(period))],
                if (period.meaning != null) ...[
                  const SizedBox(height: 14),
                  Text(period.meaning!.of(lang), key: const ValueKey('dasha-meaning'), style: const TextStyle(fontSize: 14.5, height: 1.55, color: Color(0xFFD9D5F5))),
                ],
              ]),
            ),
            const SizedBox(height: 18),
            Text(s.dashaSubs.toUpperCase(), style: const TextStyle(color: Night.cyan, fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
            const SizedBox(height: 10),
            for (final sub in period.subs.where((sub) => !free || _running(sub)))
              Container(
                key: ValueKey('dasha-sub-${sub.lord.en}'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Night.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _running(sub) ? Night.cyan.withValues(alpha: .6) : Night.line),
                  boxShadow: _running(sub) ? [BoxShadow(color: Night.cyan.withValues(alpha: .18), blurRadius: 14)] : null,
                ),
                child: Opacity(
                  opacity: !_today.isBefore(sub.end) && !_running(sub) ? 0.55 : 1,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      PlanetIcon(sub.lord.en, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(sub.lord.of(lang), style: TextStyle(fontSize: 15.5, fontWeight: _running(sub) ? FontWeight.w800 : FontWeight.w700)),
                          Text('${_date(sub.start)} – ${_date(sub.end)}', style: const TextStyle(fontSize: 12, color: Night.muted)),
                        ]),
                      ),
                    ]),
                    if (_running(sub)) ...[const SizedBox(height: 10), _bar(_progress(sub))],
                    if (sub.meaning != null) ...[
                      const SizedBox(height: 10),
                      Text(sub.meaning!.of(lang), style: const TextStyle(fontSize: 13, height: 1.5, color: Night.muted)),
                    ],
                  ]),
                ),
              ),
            if (free && period.subs.any((sub) => !_running(sub)))
              PremiumHint(label: s.dashaHint, source: 'dasha', subject: period.lord.of(lang)),
          ]),
        ),
      ),
    );
  }
}
