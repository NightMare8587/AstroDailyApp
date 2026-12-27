import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/match.dart';
import '../../core/api/models.dart';
import '../../core/i18n/strings.dart';
import '../../core/state/auth.dart';
import '../../core/state/chart.dart';
import '../../core/state/providers.dart';
import '../../core/theme/tokens.dart';
import '../ask/open_dhruv.dart';
import 'match_result_checks.dart';
import 'match_result_header.dart';
import 'match_result_score.dart';
import 'match_result_sheet.dart';
import 'match_result_summary.dart';
import 'match_share_card.dart';

/// The 36-point match between the signed-in person and a saved person.
class MatchResultPage extends ConsumerStatefulWidget {
  const MatchResultPage({super.key, required this.profile});
  final BirthProfile profile;

  @override
  ConsumerState<MatchResultPage> createState() => _MatchResultPageState();
}

class _MatchResultPageState extends ConsumerState<MatchResultPage> {
  bool _swap = false;
  bool _sharing = false;

  Future<void> _openDetail(
    MatchResult match,
    MatchPart part,
    String lang,
    Strings s,
  ) async {
    final ask = await showMatchSheet<bool>(
      context,
      (_) => MatchDetailSheet(match: match, part: part, lang: lang, s: s),
    );
    if (mounted && ask == true) {
      openDhruvTopic(context, matchAskTopic(match, s, part: part));
    }
  }

  Future<void> _share(
    BuildContext buttonContext,
    MatchResult match,
    String lang,
    Strings s,
  ) async {
    if (_sharing) return;
    final button = buttonContext.findRenderObject();
    if (button is! RenderBox || !button.hasSize) return;
    final origin = button.localToGlobal(Offset.zero) & button.size;
    setState(() => _sharing = true);
    try {
      final firstName = ref.read(authProvider).user?.firstName;
      await MatchShareCard.fromMatch(
        match,
        lang,
        yourFirstName: firstName,
      ).share(origin: origin);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s.matchShareFailed)));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final lang = settings.lang;
    final request = (widget.profile.id, _swap);
    final match = ref.watch(matchProvider(request));
    return Scaffold(
      backgroundColor: Night.night950,
      appBar: AppBar(
        backgroundColor: Night.night950,
        elevation: 0,
        title: Text(s.matchTitle),
        actions: [
          IconButton(
            key: const ValueKey('match-swap'),
            tooltip: s.matchSwap,
            onPressed: () => setState(() => _swap = !_swap),
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Night.indigo.withValues(alpha: .48), Night.night950],
          ),
        ),
        child: SafeArea(
          child: match.when(
            loading: () => const Center(
              child: CircularProgressIndicator(key: ValueKey('match-loading')),
            ),
            error: (_, _) => Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      s.matchFailed,
                      key: const ValueKey('match-failed'),
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      key: const ValueKey('match-retry'),
                      onPressed: () => ref.invalidate(matchProvider(request)),
                      child: Text(s.tryAgain),
                    ),
                  ],
                ),
              ),
            ),
            data: (result) => SingleChildScrollView(
              key: ValueKey(request),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MatchResultHeader(match: result, lang: lang, s: s),
                  const SizedBox(height: 12),
                  MatchResultChecks(
                    parts: result.parts,
                    lang: lang,
                    s: s,
                    onCheck: (part) => _openDetail(result, part, lang, s),
                  ),
                  const SizedBox(height: 10),
                  MatchResultSummary(match: request, s: s),
                  const SizedBox(height: 16),
                  _actions(result, lang, s),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actions(MatchResult result, String lang, Strings s) {
    final ask = MatchActionButton(
      key: const ValueKey('match-ask'),
      label: s.matchAskDhruv,
      onPressed: () => openDhruvTopic(context, matchAskTopic(result, s)),
    );
    final share = Builder(
      builder: (context) => MatchActionButton(
        key: const ValueKey('match-share'),
        label: s.matchShareScore,
        primary: true,
        onPressed: _sharing ? null : () => _share(context, result, lang, s),
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <
            MediaQuery.textScalerOf(context).scale(230)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [ask, const SizedBox(height: 8), share],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: ask),
              const SizedBox(width: 8),
              Expanded(child: share),
            ],
          ),
        );
      },
    );
  }
}
