import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/followups.dart';
import '../../core/i18n/friendly_date.dart';
import '../../core/state/followups.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';

/// "Shall I ask how it went?" for one event, with Yes and No. Used under a reply in the chat and in the list.
class FollowupOfferCard extends ConsumerWidget {
  const FollowupOfferCard(this.offer, {super.key, this.onSeeList});

  final DhruvFollowup offer;
  final VoidCallback? onSeeList; // where an event can be removed when ten are kept; null inside the list itself

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final busy = ref.watch(followupsProvider.select((f) => f.busy != null));
    final problem = ref.watch(followupsProvider.select((f) => f.problemOf(offer.id)));
    final notifier = ref.read(followupsProvider.notifier);

    Future<void> yes() async {
      final toaster = ref.read(toasterProvider);
      if (await notifier.accept(offer.id)) toaster.success(s.offerDone, key: const ValueKey('offer-done'));
    }

    const buttonSize = Size(72, 44);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Night.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Night.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.offerTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('${offer.label} · ${friendlyDate(offer.date, settings.lang)}', style: const TextStyle(color: Night.muted, fontSize: 13, height: 1.4)),
          if (problem != null) ...[
            const SizedBox(height: 6),
            Text(
              problem == FollowupProblem.full ? s.offerFull : s.offerFailed,
              key: const ValueKey('offer-problem'),
              style: const TextStyle(color: Night.rose, fontSize: 13, height: 1.4),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton(
                key: ValueKey('offer-yes-${offer.id}'),
                style: FilledButton.styleFrom(minimumSize: buttonSize),
                onPressed: busy ? null : yes,
                child: Text(s.yes),
              ),
              OutlinedButton(
                key: ValueKey('offer-no-${offer.id}'),
                style: OutlinedButton.styleFrom(minimumSize: buttonSize, foregroundColor: Night.text, side: const BorderSide(color: Night.line)),
                onPressed: busy ? null : () => notifier.decline(offer.id),
                child: Text(s.no),
              ),
              if (problem == FollowupProblem.full && onSeeList != null)
                TextButton(
                  key: const ValueKey('offer-see-list'),
                  style: TextButton.styleFrom(minimumSize: buttonSize),
                  onPressed: onSeeList,
                  child: Text(s.offerSeeList),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
