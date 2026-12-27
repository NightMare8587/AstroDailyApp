import 'package:flutter/material.dart';

import '../../core/api/chat.dart';
import '../../core/theme/tokens.dart';
import '../ask/dhruv_avatar.dart';
import '../ask/open_dhruv.dart';
import 'today_style.dart';

/// "Ask Astro anything…": a slim bar pinned above the tabs on Today. A tap opens the chat. It replaces the old "Ask
/// about this" button, so the page gains a way into the chat without another box.
class AskBar extends StatelessWidget {
  const AskBar({super.key, required this.hint, required this.onTap});
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, 0),
      child: Material(
        color: Night.surfaceRaised,
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          key: const ValueKey('ask-bar'),
          borderRadius: BorderRadius.circular(99),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            child: Row(
              children: [
                const DhruvAvatar(size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TodayType.body,
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: Night.glow,
                  ),
                  child: const Icon(
                    Icons.arrow_upward_rounded,
                    size: 18,
                    color: Night.night950,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The same bar pinned to the bottom of a page that is opened on top of the tabs (Calendar, Week, Muhurta, Date check).
/// A tap opens Dhruv with the page's context.
class AskPageBar extends StatelessWidget {
  const AskPageBar({super.key, required this.hint, required this.topic});
  final String hint;
  final AskTopic topic;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Color(0xF207061A), border: Border(top: BorderSide(color: Night.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: Gap.s),
          child: AskBar(hint: hint, onTap: () => openDhruvTopic(context, topic)),
        ),
      ),
    );
  }
}
