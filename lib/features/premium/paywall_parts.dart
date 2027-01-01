import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

import 'paywall_price.dart';
import 'price_shimmer.dart';

/// Free is for comparison. The paid cards can be selected independently of price availability.
class PlanCards extends StatelessWidget {
  const PlanCards({
    super.key,
    required this.s,
    required this.selected,
    required this.onSelect,
    required this.hasMonthly,
    required this.hasYearly,
    required this.monthly,
    required this.yearly,
    required this.loading,
    required this.showPriceError,
    this.abroad = false,
  });

  final Strings s;
  final String selected;
  final ValueChanged<String> onSelect;
  final bool hasMonthly, hasYearly, loading, showPriceError;
  final bool abroad; // the phone is known to be outside India
  final PaywallPrice? monthly, yearly;

  @override
  Widget build(BuildContext context) {
    final monthlyAmount = monthly?.amount;
    final yearlyAmount = yearly?.amount;
    final save =
        monthlyAmount != null &&
            yearlyAmount != null &&
            monthly?.currency != null &&
            monthly?.currency == yearly?.currency
        ? (100 - (yearlyAmount * 100 / (monthlyAmount * 12))).round()
        : 0;
    final perMonth = yearly?.perMonth(s.lang);
    final currency = monthly?.currency ?? yearly?.currency;
    final rupees = !abroad && (currency == null || currency == 'INR');
    final missingPrice = !loading && showPriceError
        ? s.pricesUnavailable
        : null;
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
                price: rupees ? '₹0' : s.planFree,
                unit: s.planForever,
              ),
            ),
            if (hasMonthly) ...[
              const SizedBox(width: Gap.s),
              Expanded(
                flex: 100,
                child: _Card(
                  key: const ValueKey('plan-monthly'),
                  name: s.planMonthly,
                  price: monthly?.text,
                  unit: monthly == null ? null : s.planPerMonth,
                  loading: loading,
                  priceError: missingPrice,
                  selected: selected == 'monthly',
                  onTap: loading ? null : () => onSelect('monthly'),
                ),
              ),
            ],
            if (hasYearly) ...[
              const SizedBox(width: Gap.s),
              Expanded(
                flex: 115,
                child: _Card(
                  key: const ValueKey('plan-yearly'),
                  name: s.planYearly,
                  price: yearly?.text,
                  unit: yearly == null
                      ? null
                      : (perMonth == null
                            ? s.planPerYear
                            : s.planApprox(perMonth)),
                  loading: loading,
                  priceError: missingPrice,
                  note: save > 0 ? s.saveYearly(save) : null,
                  badge: yearly == null ? null : s.planBest,
                  selected: selected == 'yearly',
                  onTap: loading ? null : () => onSelect('yearly'),
                ),
              ),
            ],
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
    this.loading = false,
    this.priceError,
    this.note,
    this.badge,
    this.selected = false,
    this.onTap,
  });
  final String name;
  final String? price, unit, priceError, note, badge;
  final bool selected, loading;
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
          if (loading) ...[
            const PriceShimmer(width: 66, height: 20),
            const SizedBox(height: 6),
            const PriceShimmer(width: 44, height: 8),
          ] else if (price case final text?) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (unit case final unit?) ...[
              const SizedBox(height: 2),
              Text(
                unit,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TodayType.caption,
              ),
            ],
          ] else if (priceError case final error?)
            Text(error, textAlign: TextAlign.center, style: TodayType.caption),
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
      fit: StackFit
          .passthrough, // keep the row's stretched height, or the badge card is only as tall as its text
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
  const CompareTable({super.key, required this.s, this.newLimits = false});
  final Strings s;
  final bool newLimits;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, _V, String, _V, String)>[
      (s.rowAreas, _V.yes, '', _V.yes, ''),
      (s.rowAreasMore, _V.lock, '', _V.yes, ''),
      (s.rowTimes, _V.lock, '', _V.yes, ''),
      (s.rowHoroscope, _V.text, s.valTeaser, _V.yes, ''),
      (s.rowReminders, _V.lock, '', _V.yes, ''),
      (s.rowAsk, _V.text, newLimits ? s.valFirstDay : s.valLimit, _V.text, s.valMore),
      (s.rowCalendar, _V.text, s.valSome, _V.text, s.valAll),
      (s.rowPlanets, _V.lock, '', _V.yes, ''),
      (s.rowMore, _V.lock, '', _V.yes, ''),
    ];
    Widget cell(_V v, String text, {bool strong = false}) => SizedBox(
      width: 72,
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
          _V.text => FittedBox(
            fit: BoxFit.scaleDown,
            // One word shrinks with large text instead of breaking in the middle; longer words still wrap.
            child: SizedBox(
              width: text.contains(' ') ? 72 : null,
              child: Text(
                text,
                textAlign: TextAlign.center,
                maxLines: text.contains(' ') ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: strong
                    ? TodayType.caption.copyWith(
                        color: Night.text,
                        fontWeight: FontWeight.w700,
                      )
                    : TodayType.caption,
              ),
            ),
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
                width: 72,
                child: Center(child: Text(s.colFree, style: TodayType.label)),
              ),
              SizedBox(
                width: 72,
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
