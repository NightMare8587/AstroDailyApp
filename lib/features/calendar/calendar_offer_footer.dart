import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../today/today_style.dart';

bool pinCalendarOffer(BuildContext context) =>
    MediaQuery.sizeOf(context).height <= 700 ||
    MediaQuery.textScalerOf(context).scale(16) >= 19;

class CalendarOfferFooter extends StatelessWidget {
  const CalendarOfferFooter({
    super.key,
    required this.offer,
    required this.ask,
  });

  final Widget? offer;
  final Widget ask;

  @override
  Widget build(BuildContext context) {
    final button = offer;
    if (button == null) return ask;
    return ColoredBox(
      color: Night.night950,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.s),
            child: button,
          ),
          ask,
        ],
      ),
    );
  }
}
