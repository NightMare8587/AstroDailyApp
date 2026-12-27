import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/strings.dart';
import '../../core/state/chart.dart';
import '../../core/theme/tokens.dart';
import 'match_result_sheet.dart';

class MatchResultSummary extends ConsumerWidget {
  const MatchResultSummary({super.key, required this.match, required this.s});

  final (String, bool) match;
  final Strings s;

  static const _title = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);
  static const _body = TextStyle(fontSize: 13, height: 1.45);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(matchSummaryProvider(match));
    return Container(
      key: const ValueKey('match-summary'),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Night.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.matchSummaryTitle, style: _title),
          const SizedBox(height: 4),
          summary.when(
            loading: () => Row(
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    key: ValueKey('summary-loading'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(s.matchSummaryWriting)),
              ],
            ),
            error: (_, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.matchSummaryFailed,
                  key: const ValueKey('summary-failed'),
                  style: _body,
                ),
                TextButton(
                  key: const ValueKey('summary-retry'),
                  onPressed: () => ref.invalidate(matchSummaryProvider(match)),
                  child: Text(s.tryAgain),
                ),
              ],
            ),
            data: (text) => LayoutBuilder(
              builder: (context, constraints) {
                final preview = TextPainter(
                  text: TextSpan(
                    text: text,
                    style: DefaultTextStyle.of(context).style.merge(_body),
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  locale: Localizations.maybeLocaleOf(context),
                  maxLines: 3,
                )..layout(maxWidth: constraints.maxWidth);
                final hasMore = preview.didExceedMaxLines;
                preview.dispose();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      key: const ValueKey('summary-text'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _body,
                    ),
                    if (hasMore)
                      TextButton(
                        key: const ValueKey('summary-read-more'),
                        onPressed: () => showMatchSheet<void>(
                          context,
                          (_) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(s.matchSummaryTitle, style: _title),
                              const SizedBox(height: 10),
                              Text(
                                text,
                                key: const ValueKey('summary-full-text'),
                                style: _body,
                              ),
                            ],
                          ),
                        ),
                        child: Text(s.matchReadMore),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
