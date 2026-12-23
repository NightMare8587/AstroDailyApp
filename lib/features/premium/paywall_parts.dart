import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

/// The three plan cards: Free (only for comparison), Monthly and Yearly (tap to choose).
/// The number in a store price text such as "₹99.00" or "₹1,299.00" (null if there is none).
double? priceNumber(String? text) {
  final m = RegExp(r'\d[\d.,]*').firstMatch(text ?? '');
  if (m == null) return null;
  var n = m.group(0)!;
  final lastSep = n.lastIndexOf(RegExp(r'[.,]'));
  if (lastSep >= 0 && n.length - lastSep - 1 <= 2) {
    n = '${n.substring(0, lastSep).replaceAll(RegExp(r'[.,]'), '')}.${n.substring(lastSep + 1)}'; // a decimal part
  } else {
    n = n.replaceAll(RegExp(r'[.,]'), ''); // thousands separators only
  }
  final v = double.tryParse(n);
  return v != null && v > 0 ? v : null;
}

class PlanCards extends StatelessWidget {
  const PlanCards({
    super.key,
    required this.s,
    required this.selected,
    required this.onSelect,
    required this.price,
    required this.monthlyInr,
    required this.yearlyInr,
  });
  final Strings s;
  final String selected; // monthly | yearly
  final ValueChanged<String> onSelect;
  final String? Function(String id)
  price; // the store's price text, if it has one
  final int? monthlyInr, yearlyInr;

  @override
  Widget build(BuildContext context) {
    // The store's own prices decide the saving and the per-month figure; the server's record is only a fallback.
    final monthly = priceNumber(price('monthly')) ?? monthlyInr?.toDouble();
    final yearly = priceNumber(price('yearly')) ?? yearlyInr?.toDouble();
    final save = (monthly != null && yearly != null && monthly > 0)
        ? (100 - (yearly * 100 / (monthly * 12))).round()
        : 0;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 100,
              child: _Card(
                key: const ValueKey('plan-free'),
                name: s.planFree,
                price: '₹0',
                unit: s.planForever,
              ),
            ),
            const SizedBox(width: Gap.s),
            if (monthlyInr != null)
              Expanded(
                flex: 100,
                child: _Card(
                  key: const ValueKey('plan-monthly'),
                  name: s.planMonthly,
                  price: price('monthly') ?? '₹$monthlyInr',
                  unit: s.planPerMonth,
                  selected: selected == 'monthly',
                  onTap: () => onSelect('monthly'),
                ),
              ),
            if (monthlyInr != null && yearlyInr != null)
              const SizedBox(width: Gap.s),
            if (yearlyInr != null)
              Expanded(
                flex: 115,
                child: _Card(
                  key: const ValueKey('plan-yearly'),
                  name: s.planYearly,
                  price: price('yearly') ?? '₹$yearlyInr',
                  unit: s.planApprox(((yearly ?? yearlyInr!) / 12).round()),
                  note: save > 0 ? s.saveYearly(save) : null,
                  badge: s.planBest,
                  selected: selected == 'yearly',
                  onTap: () => onSelect('yearly'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.name,
    required this.price,
    required this.unit,
    this.note,
    this.badge,
    this.selected = false,
    this.onTap,
  });
  final String name, price, unit;
  final String? note, badge;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 128),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: Gap.m),
      decoration: BoxDecoration(
        color: selected ? Night.surfaceRaised : Night.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? Night.violet : Colors.transparent,
          width: 2,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: Night.violet.withValues(alpha: .4),
                  blurRadius: 22,
                ),
              ]
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TodayType.bodyStrong,
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              price,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unit,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TodayType.caption,
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(
              note!,
              key: const ValueKey('plan-save'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TodayType.caption.copyWith(
                color: Night.teal,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
    final tappable = onTap == null
        ? body
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: body,
          );
    if (badge == null) return tappable;
    return Stack(
      fit: StackFit.passthrough, // keep the row's stretched height, or the badge card is only as tall as its text
      clipBehavior: Clip.none,
      children: [
        tappable,
        Positioned(
          top: -10,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                gradient: Night.glow,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Text(
                badge!,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

enum _V { yes, lock, text }

/// Free against Premium, row by row, using what the app really gates.
class CompareTable extends StatelessWidget {
  const CompareTable({super.key, required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, _V, String, _V, String)>[
      (s.rowAreas, _V.yes, '', _V.yes, ''),
      (s.rowAreasMore, _V.lock, '', _V.yes, ''),
      (s.rowTimes, _V.lock, '', _V.yes, ''),
      (s.rowHoroscope, _V.text, s.valTeaser, _V.yes, ''),
      (s.rowReminders, _V.lock, '', _V.yes, ''),
      (s.rowAsk, _V.text, s.valLimit, _V.text, s.valMore),
      (s.rowCalendar, _V.text, s.valSome, _V.text, s.valAll),
      (s.rowPlanets, _V.lock, '', _V.yes, ''),
      (s.rowMore, _V.lock, '', _V.yes, ''),
    ];
    Widget cell(_V v, String text, {bool strong = false}) => SizedBox(
      width: 64,
      child: Center(
        child: switch (v) {
          _V.yes => const Icon(
            Icons.check_rounded,
            size: 20,
            color: Night.teal,
          ),
          _V.lock => const Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: Night.muted,
          ),
          _V.text => Text(
            text,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: strong
                ? TodayType.caption.copyWith(
                    color: Night.text,
                    fontWeight: FontWeight.w700,
                  )
                : TodayType.caption,
          ),
        },
      ),
    );
    return TodayCard(
      key: const ValueKey('compare-table'),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(child: SizedBox()),
              SizedBox(
                width: 64,
                child: Center(child: Text(s.colFree, style: TodayType.label)),
              ),
              SizedBox(
                width: 64,
                child: Center(
                  child: Text(
                    s.colPremium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TodayType.label.copyWith(color: Night.text),
                  ),
                ),
              ),
            ],
          ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.$1,
                      style: TodayType.body.copyWith(color: Night.text),
                    ),
                  ),
                  cell(r.$2, r.$3),
                  cell(r.$4, r.$5, strong: true),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Two small cards that say what the two best features feel like.
class PeekCards extends StatelessWidget {
  const PeekCards({super.key, required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context) {
    Widget c(IconData icon, Color color, String title, String body) => Expanded(
      child: TodayCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: Gap.s),
            Text(title, style: TodayType.bodyStrong),
            const SizedBox(height: 4),
            Text(body, style: TodayType.caption),
          ],
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          c(Icons.schedule_rounded, Night.gold, s.peekTimes, s.peekTimesBody),
          const SizedBox(width: Gap.s),
          c(Icons.nightlight_round, Night.violet, s.peekSky, s.peekSkyBody),
        ],
      ),
    );
  }
}
