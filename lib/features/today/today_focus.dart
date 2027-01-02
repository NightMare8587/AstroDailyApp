import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The part of Today that a tapped notification named: a "For today" card's kind, 'best_time' or 'horoscope'.
class TodayFocus extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final todayFocusProvider = NotifierProvider<TodayFocus, String?>(TodayFocus.new);

/// Scrolls [child] into view, once, when it is the part asked for. That may be after its data arrives.
class TodayAnchor extends ConsumerStatefulWidget {
  const TodayAnchor({super.key, required this.names, required this.child});
  final Set<String> names;
  final Widget child;

  @override
  ConsumerState<TodayAnchor> createState() => _TodayAnchorState();
}

class _TodayAnchorState extends ConsumerState<TodayAnchor> {
  bool _scheduled = false;

  @override
  Widget build(BuildContext context) {
    final focus = ref.watch(todayFocusProvider);
    if (focus != null && widget.names.contains(focus) && !_scheduled) {
      _scheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scheduled = false;
        if (!mounted || ref.read(todayFocusProvider) != focus) return;
        ref.read(todayFocusProvider.notifier).set(null);
        Scrollable.ensureVisible(context, alignment: .1, duration: const Duration(milliseconds: 300));
      });
    }
    return widget.child;
  }
}
