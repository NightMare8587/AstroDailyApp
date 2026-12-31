import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/followups.dart';
import '../../core/i18n/friendly_date.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/followups.dart';
import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../../core/toast.dart';
import 'followup_offer_card.dart';

/// The events the person told Dhruv about: open offers with Yes and No, then the ones he follows, soonest first.
class FollowupsPage extends ConsumerStatefulWidget {
  const FollowupsPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FollowupsPage()));

  @override
  ConsumerState<FollowupsPage> createState() => _FollowupsPageState();
}

class _FollowupsPageState extends ConsumerState<FollowupsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(followupsProvider.notifier).refresh());
    });
  }

  Future<void> _remove(DhruvFollowup f, Strings s) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Night.surface,
        title: Text(s.followupsRemoveTitle),
        content: Text('${f.label}\n${s.followupsRemoveBody}'),
        actions: [
          TextButton(key: const ValueKey('followup-remove-no'), onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
          TextButton(key: const ValueKey('followup-remove-yes'), onPressed: () => Navigator.pop(c, true), child: Text(s.followupsRemove)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final toaster = ref.read(toasterProvider);
    if (!await ref.read(followupsProvider.notifier).remove(f.id)) {
      toaster.error(s.followupsRemoveFailed, key: const ValueKey('followup-remove-failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final st = ref.watch(followupsProvider);

    Widget centered(List<Widget> children) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
      child: Text(text, style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w600)),
    );

    Widget row(DhruvFollowup f) => Container(
      key: ValueKey('followup-${f.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
      decoration: BoxDecoration(color: Night.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: Night.line)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            Text(friendlyDate(f.date, settings.lang), style: const TextStyle(color: Night.muted, fontSize: 13)),
          ]),
        ),
        IconButton(
          key: ValueKey('followup-remove-${f.id}'),
          tooltip: s.followupsRemove,
          icon: const Icon(Icons.delete_outline_rounded, color: Night.muted, size: 20),
          onPressed: st.busy != null ? null : () => _remove(f, s),
        ),
      ]),
    );

    final Widget body;
    if (st.hasAny) {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Text(s.followupsNote, style: const TextStyle(color: Night.muted, fontSize: 13.5, height: 1.5)),
          if (st.offers.isNotEmpty) heading(s.followupsOffers),
          for (final f in st.offers) FollowupOfferCard(f, key: ValueKey('followup-${f.id}')),
          if (st.kept.isNotEmpty) heading(s.followupsKept),
          for (final f in st.kept) row(f),
        ],
      );
    } else if (st.loaded) {
      body = centered([
        Text(s.followupsEmpty, key: const ValueKey('followups-empty'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, height: 1.5)),
      ]);
    } else if (st.loadFailed) {
      body = centered([
        Text(s.loadError, key: const ValueKey('followups-failed'), textAlign: TextAlign.center, style: const TextStyle(color: Night.muted)),
        const SizedBox(height: 12),
        TextButton(key: const ValueKey('followups-retry'), onPressed: () => ref.read(followupsProvider.notifier).refresh(), child: Text(s.retry)),
      ]);
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return StarryScaffold(
      title: Text(s.followupsTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      body: body,
    );
  }
}
