import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/starry_background.dart';
import '../../core/theme/tokens.dart';
import '../../core/state/auth.dart';
import '../ask/ask_screen.dart';
import '../auth/consent_screen.dart';
import '../chart/chart_screen.dart';
import '../me/me_screen.dart';
import '../today/today_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).s;
    // A newly signed-in person agrees to how their data is used before anything else.
    if (ref.watch(authProvider.select((a) => a.needsConsent))) return const ConsentScreen();
    final items = [
      (Icons.auto_awesome_rounded, s.today),
      (Icons.grid_view_rounded, s.chart),
      (Icons.chat_bubble_outline_rounded, s.ask),
      (Icons.person_outline_rounded, s.me),
    ];
    return Scaffold(
      backgroundColor: Night.night950,
      body: StarryBackground(
        child: IndexedStack(index: _tab, children: const [TodayScreen(), ChartScreen(), AskScreen(), MeScreen()]),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Color(0xD908071A), border: Border(top: BorderSide(color: Night.line))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: _tab == i,
                    label: items[i].$2,
                    child: InkWell(
                      key: ValueKey('tab-$i'),
                      onTap: () => setState(() => _tab = i),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 34,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: _tab == i ? Night.glow : null,
                            color: _tab == i ? null : Colors.transparent,
                            borderRadius: BorderRadius.circular(11),
                            boxShadow: _tab == i ? const [BoxShadow(color: Color(0x667B5CFF), blurRadius: 14)] : null,
                          ),
                          child: Icon(items[i].$1, size: 19, color: _tab == i ? Night.night950 : Night.muted),
                        ),
                        const SizedBox(height: 3),
                        Text(items[i].$2, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _tab == i ? Night.text : Night.muted)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
