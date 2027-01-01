import 'package:flutter/material.dart';

import '../core/api/models.dart';
import '../core/theme/tokens.dart';
import '../features/premium/paywall_page.dart';
import '../features/today/today_style.dart';
import 'words.dart';

/// PREVIEW ONLY. A free person's "Best time today": their own line, the time hidden, and Rahu Kaal.
class PreviewLockedBestTime extends StatelessWidget {
  const PreviewLockedBestTime({super.key, required this.card, required this.title});
  final DayCard card;
  final String title;

  @override
  Widget build(BuildContext context) {
    final lang = Localizations.localeOf(context).languageCode;
    final w = W(lang);
    final rahu = card.rahuKaal;
    void open() => PaywallPage.openLocked(context, 'best_time');
    return TodayCard(
      key: const ValueKey('best-time-locked'),
      onTap: open,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.lock_outline_rounded, color: Night.gold, size: 18),
          const SizedBox(width: Gap.s),
          Expanded(child: Text(title, style: TodayType.title)),
          Text('••:•• – ••:••', style: TodayType.title.copyWith(color: Night.muted, letterSpacing: 1)),
        ]),
        const SizedBox(height: 8),
        // An outline: this screen already has enough that glows.
        OutlinedButton(
          onPressed: open,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            foregroundColor: Night.text,
            side: BorderSide(color: Night.violet.withValues(alpha: .8)),
            shape: const StadiumBorder(),
          ),
          child: Text(w.seeBestTime, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        ),
        if (rahu != null) ...[
          const SizedBox(height: 10),
          Row(children: [
            Container(width: 8, height: 8, decoration: const BoxDecoration(color: Night.rose, shape: BoxShape.circle)),
            const SizedBox(width: Gap.s),
            Text('${rahu.label} ${rahu.range}', style: TodayType.bodyStrong),
          ]),
        ],
      ]),
    );
  }
}
