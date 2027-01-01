import 'package:flutter/material.dart';

import '../../core/i18n/strings.dart';
import '../../core/theme/tokens.dart';
import '../decision/decision_button.dart';
import '../today/today_style.dart';

/// What the widget sheet shows when Android was asked and no new widget has been seen. It may have been cancelled, have
/// failed or still be coming, so nothing here says which.
class WidgetNotSeen extends StatelessWidget {
  const WidgetNotSeen({super.key, required this.s, required this.busy, required this.onRetry, required this.onSettings});
  final Strings s;
  final bool busy;
  final VoidCallback onRetry;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(s.widgetNotSeen, key: const ValueKey('widget-not-seen'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, height: 1.45, color: Night.text)),
          ),
          DecisionButton(key: const ValueKey('widget-retry'), label: s.retry, busy: busy, onTap: onRetry),
          const SizedBox(height: 16),
          Text(s.widgetSettingsLine, textAlign: TextAlign.center, style: TodayType.caption),
          TextButton(
            key: const ValueKey('widget-settings'),
            onPressed: onSettings,
            child: Text(s.widgetOpenSettings, textAlign: TextAlign.center, style: const TextStyle(color: Night.muted, decoration: TextDecoration.underline)),
          ),
          TextButton(key: const ValueKey('widget-later'), onPressed: () => Navigator.of(context).pop(), child: Text(s.close, style: const TextStyle(color: Night.muted))),
        ]),
      );
}
