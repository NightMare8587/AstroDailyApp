import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/billing.dart';
import '../../core/app_moments/app_moments.dart';
import '../../core/i18n/strings.dart';
import '../../core/notifications/quick_ask.dart';
import '../../core/state/auth.dart';
import '../../core/state/billing.dart';
import '../../core/state/decision.dart';
import '../../core/state/dhruv_frequency.dart';
import '../../core/state/notify_plan.dart';
import 'notify_level_row.dart';
import '../../core/state/followups.dart';
import '../../core/state/people.dart';
import '../../core/analytics/analytics.dart';
import '../../core/state/providers.dart';
import '../../core/toast.dart';
import '../auth/account_section.dart';
import '../../core/theme/tokens.dart';
import '../ask/followups_page.dart';
import '../decision/answer_screen.dart';
import '../widget_offer/widget_sheet.dart';
import '../family/family_page.dart';
import '../premium/paywall_page.dart';
import '../premium/premium_account_card.dart';
import 'city_picker.dart';
import 'dhruv_frequency_row.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final ctl = ref.read(settingsProvider.notifier);
    final signedIn = ref.watch(authProvider).signedIn;
    final user = ref.watch(authProvider).user;
    final hasAnswer = (user?.hardPaywall == true || user?.openStart == true) &&
        ref.watch(decisionProvider).value?.answer != null;

    Widget langChoice(String code, String label) {
      final on = settings.lang == code;
      return GestureDetector(
        key: ValueKey('lang-$code'),
        behavior: HitTestBehavior.opaque,
        onTap: () => ctl.setLang(code),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(color: on ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(99)),
          child: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? Night.night950 : Night.muted),
          ),
        ),
      );
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 48),
        children: [
          () {
            final rateStyle = TextButton.styleFrom(
              foregroundColor: Night.text,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              visualDensity: VisualDensity.compact,
              textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700),
            );
            void onRate() =>
                ref.read(appMomentsProvider.notifier).openStoreListing();
            final large = MediaQuery.textScalerOf(context).scale(14) >= 21;
            if (large) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.me, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22)),
                  TextButton(
                    key: const ValueKey('me-rate'),
                    onPressed: onRate,
                    style: rateStyle,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rate_rounded, size: 18, color: Night.gold),
                        const SizedBox(width: 6),
                        Flexible(child: Text(s.rateApp)),
                      ],
                    ),
                  ),
                ],
              );
            }
            return Row(children: [
              Expanded(child: Text(s.me, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 22))),
              Flexible(
                child: TextButton.icon(
                  key: const ValueKey('me-rate'),
                  onPressed: onRate,
                  icon: const Icon(Icons.star_rate_rounded, size: 18, color: Night.gold),
                  label: Text(s.rateApp),
                  style: rateStyle,
                ),
              ),
            ]);
          }(),
          const SizedBox(height: 18),
          const AccountSection(),
          const SizedBox(height: 14),
          const _PremiumRow(),
          if (hasAnswer) ...[
            const SizedBox(height: 14),
            _Group(children: [
              _SettingRow(
                key: const ValueKey('me-answer'),
                icon: Icons.event_available_outlined,
                title: s.decYourAnswer,
                chevron: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AnswerPage())),
              ),
            ]),
          ],
          _SectionLabel(s.preferences),
          _Group(
            children: [
              _SettingRow(
                icon: Icons.translate_rounded,
                title: s.language,
                trailing: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: Night.surfaceRaised, borderRadius: BorderRadius.circular(99)),
                  child: Wrap(children: [langChoice('en', 'English'), langChoice('hi', 'हिन्दी')]),
                ),
              ),
              _SettingRow(
                key: const ValueKey('me-city'),
                icon: Icons.place_outlined,
                title: s.homeCity,
                value: homeCityLabel(ref),
                chevron: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityPickerPage())),
              ),
              if (signedIn && (ref.watch(authProvider).user?.consented ?? false)) const _FamilyRow(),
              if (ref.watch(pushServiceProvider) != null) ...[
                _DailyReminderRow(s: s),
                if (ref.watch(dailyReminderProvider).value?.on ?? false) _ReminderTimeRow(s: s),
                _PushSwitchRow(s: s, title: s.transitAlerts, note: s.transitAlertsNote, provider: transitAlertsProvider,
                    switchKey: 'me-transit-alerts', errorKey: 'alerts', icon: Icons.notifications_none_rounded),
                _PushSwitchRow(s: s, title: s.extraTips, note: s.extraTipsNote, provider: extraTipsProvider,
                    switchKey: 'me-extra-tips', errorKey: 'tips', icon: Icons.lightbulb_outline_rounded),
                _PushSwitchRow(s: s, title: s.worshipReminder, note: s.worshipReminderNote, provider: worshipReminderProvider,
                    switchKey: 'me-worship', errorKey: 'worship', icon: Icons.self_improvement_rounded),
              ],
              // The daily plan's setting takes the place of Dhruv's.
              if (ref.watch(notifyPlanProvider.select((p) => p?.on ?? false)))
                const NotifyLevelRow()
              else if (ref.watch(dhruvFrequencyProvider.select((f) => f != null)))
                const DhruvFrequencyRow(),
              if (signedIn && ref.watch(followupsProvider.select((f) => f.hasAny)))
                _SettingRow(
                  key: const ValueKey('me-followups'),
                  icon: Icons.event_note_outlined,
                  title: s.followupsTitle,
                  chevron: true,
                  onTap: () => FollowupsPage.open(context),
                ),
              if (signedIn)
                _PushSwitchRow(s: s, title: s.offers, note: s.offersNote, provider: offersProvider,
                    switchKey: 'me-offers', errorKey: 'offers', icon: Icons.local_offer_outlined),
              if (ref.watch(quickAskChannelProvider) != null)
                _NotificationSwitchRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: s.quickReplyNotification,
                  note: s.quickReplyNotificationNote,
                  toggle: Switch(
                    key: const ValueKey('me-quick-ask'),
                    value: ref.watch(quickAskEnabledProvider),
                    onChanged: (on) async {
                      await ref.read(quickAskEnabledProvider.notifier).set(on);
                      if (!on || !context.mounted) return;
                      await askForPushOnce(ref, quickAsk: true);
                      if (context.mounted) ref.read(quickAskSyncProvider)?.call();
                    },
                  ),
                ),
              if (ref.watch(widgetPinnerProvider) != null)
                _SettingRow(
                  key: const ValueKey('me-add-widget'),
                  icon: Icons.widgets_outlined,
                  title: s.homeWidget,
                  value: s.addWidget,
                  chevron: true,
                  onTap: () => unawaited(showWidgetSheet(context, source: 'me')),
                ),
            ],
          ),
          if (ref.watch(helpDeskProvider) != null) ...[
            _SectionLabel(s.support),
            _Group(
              children: [
                _SettingRow(
                  key: const ValueKey('me-help'),
                  icon: Icons.support_agent_rounded,
                  title: s.helpDesk,
                  chevron: true,
                  onTap: () => _openHelpDesk(context, ref),
                ),
              ],
            ),
          ],
          if (signedIn) ...[_SectionLabel(s.account), const AccountActions()],
          const SizedBox(height: 28),
          Text(
            s.about,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Night.muted, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}

/// "My family", with how many people are saved besides the user.
class _FamilyRow extends ConsumerWidget {
  const _FamilyRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final profiles = ref.watch(profilesProvider).value;
    final count = profiles == null ? null : familyOf(profiles).length;
    return _SettingRow(
      key: const ValueKey('me-family'),
      icon: Icons.group_outlined,
      title: s.familyTitle,
      value: count == null ? null : (count == 0 ? s.familyAdd : '$count'),
      chevron: true,
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FamilyPage())),
    );
  }
}

/// A small grey heading above a group, like "Account" or "Preferences".
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 26, 0, 10),
    child: Text(
      text,
      style: const TextStyle(color: Night.muted, fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
}

/// One rounded card holding rows, with a thin line between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) rows.add(const Divider(height: 1, thickness: 1, indent: 52, color: Night.line));
      rows.add(children[i]);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Night.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Night.line),
      ),
      child: Column(children: rows),
    );
  }
}

/// An icon, a title, and on the right either a value with an arrow or any widget (a switch, a choice).
class _SettingRow extends StatelessWidget {
  const _SettingRow({super.key, required this.icon, required this.title, this.value, this.trailing, this.chevron = false, this.onTap});
  final IconData icon;
  final String title;
  final String? value;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(14) >= 21 &&
        (value != null || trailing != null);
    const titleStyle = TextStyle(fontWeight: FontWeight.w600, fontSize: 15);
    const valueStyle = TextStyle(color: Night.muted, fontSize: 14);
    Widget? extra = trailing ?? (value == null ? null : Text(value!, style: valueStyle));
    const chevronIcon = Padding(
      padding: EdgeInsets.only(left: 6),
      child: Icon(Icons.chevron_right_rounded, size: 20, color: Night.muted),
    );
    if (stacked) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 22, color: Night.text),
                  const SizedBox(width: 14),
                  Expanded(child: Text(title, style: titleStyle)),
                  if (chevron) chevronIcon,
                ],
              ),
              if (extra != null)
                Padding(
                  padding: const EdgeInsets.only(left: 36, top: 6),
                  child: trailing != null
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: trailing,
                        )
                      : extra,
                ),
            ],
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: Night.text),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: titleStyle)),
            const SizedBox(width: 12),
            if (value != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: Text(value!, textAlign: TextAlign.end, style: valueStyle),
              ),
            if (trailing != null) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: trailing)),
            if (chevron) chevronIcon,
          ],
        ),
      ),
    );
  }
}

/// Sign out and delete, as two plain rows in their own group at the bottom.
class AccountActions extends ConsumerWidget {
  const AccountActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider).s;
    final busy = ref.watch(authProvider).busy;
    return _Group(
      children: [
        _SettingRow(key: const ValueKey('sign-out'), icon: Icons.logout_rounded, title: s.signOut, onTap: busy ? null : () => confirmSignOut(context, ref)),
        InkWell(
          key: const ValueKey('delete-account'),
          onTap: busy ? null : () => confirmDeleteAccount(context, ref),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                const Icon(Icons.delete_outline_rounded, size: 22, color: Night.rose),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    s.deleteAccount,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: Night.rose),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "Daily reminder": a switch. Turning it on asks the phone for permission (the only time we ask).
class _DailyReminderRow extends ConsumerWidget {
  const _DailyReminderRow({required this.s});
  final Strings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final daily = ref.watch(dailyReminderProvider);
    final ctl = ref.read(dailyReminderProvider.notifier);
    Future<void> change(bool on) async {
      final toaster = ref.read(toasterProvider);
      ref.read(analyticsProvider).event(AnalyticsEvent.remindersToggled, {'on': on ? 1 : 0, 'kind': 'daily'});
      try {
        await ctl.setOn(on);
        if (ctl.denied) toaster.info(s.notifyDenied, key: const ValueKey('daily-denied'), duration: const Duration(seconds: 6));
      } catch (_) {
        toaster.error(s.loadError, key: const ValueKey('daily-error'));
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          const Icon(Icons.wb_twilight_rounded, size: 22, color: Night.text),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.dailyReminder, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(s.dailyReminderNote, style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
              ],
            ),
          ),
          Switch(key: const ValueKey('me-daily-reminder'), value: daily.value?.on ?? false, onChanged: daily.isLoading ? null : change),
        ],
      ),
    );
  }
}

/// The time of day the reminder comes (local time at the person's city), shown while the reminder is on.
class _ReminderTimeRow extends ConsumerWidget {
  const _ReminderTimeRow({required this.s});
  final Strings s;

  TimeOfDay _parse(String t) {
    final p = t.split(':');
    return TimeOfDay(hour: int.tryParse(p.first) ?? 7, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 30);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final time = _parse(ref.watch(dailyReminderProvider).value?.time ?? '07:30');
    return _SettingRow(
      key: const ValueKey('me-daily-time'),
      icon: Icons.schedule_rounded,
      title: s.reminderTime,
      value: MaterialLocalizations.of(context).formatTimeOfDay(time),
      chevron: true,
      onTap: () async {
        final picked = await showTimePicker(context: context, initialTime: time);
        if (picked == null) return;
        final text = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
        try {
          await ref.read(dailyReminderProvider.notifier).setTime(text);
        } catch (_) {
          ref.read(toasterProvider).error(s.loadError, key: const ValueKey('daily-error'));
        }
      },
    );
  }
}

class _PushSwitchRow extends ConsumerWidget {
  const _PushSwitchRow({required this.s, required this.title, required this.note, required this.provider,
      required this.switchKey, required this.errorKey, required this.icon});
  final Strings s;
  final String title, note, switchKey, errorKey;
  final AsyncNotifierProvider<PushSwitch, bool> provider;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(provider);
    final ctl = ref.read(provider.notifier);
    Future<void> change(bool on) async {
      final toaster = ref.read(toasterProvider);
      ref.read(analyticsProvider).event(AnalyticsEvent.remindersToggled, {'on': on ? 1 : 0});
      try {
        await ctl.set(on);
        if (ctl.denied) toaster.info(s.notifyDenied, key: ValueKey('$errorKey-denied'), duration: const Duration(seconds: 6));
      } catch (_) {
        toaster.error(s.loadError, key: ValueKey('$errorKey-error'));
      }
    }

    return _NotificationSwitchRow(
      icon: icon,
      title: title,
      note: note,
      toggle: Switch(key: ValueKey(switchKey), value: alerts.value ?? false, onChanged: alerts.isLoading ? null : change),
    );
  }
}

class _NotificationSwitchRow extends StatelessWidget {
  const _NotificationSwitchRow({
    required this.icon,
    required this.title,
    required this.note,
    required this.toggle,
  });

  final IconData icon;
  final String title, note;
  final Switch toggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      child: Row(
        children: [
          Icon(icon, size: 22, color: Night.text),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 2),
                Text(note, style: const TextStyle(color: Night.muted, fontSize: 12.5, height: 1.4)),
              ],
            ),
          ),
          toggle,
        ],
      ),
    );
  }
}

class _PremiumRow extends ConsumerWidget {
  const _PremiumRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final s = settings.s;
    final sub = ref.watch(subscriptionProvider).value ?? Subscription.free;
    if (sub.premium) {
      return PremiumAccountCard(subscription: sub, onOpen: () => PaywallPage.open(context, 'me'));
    }

    return InkWell(
      key: const ValueKey('me-premium'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => PaywallPage.open(context, 'me'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Night.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sub.premium ? Night.teal.withValues(alpha: .5) : Night.line),
        ),
        child: Row(
          children: [
            const Icon(Icons.workspace_premium_rounded, size: 22, color: Night.gold),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.seePremium, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    s.seeWhatPremiumAdds,
                    key: const ValueKey('me-premium-line'),
                    style: const TextStyle(color: Night.muted, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Night.muted),
          ],
        ),
      ),
    );
  }
}

/// Opens the mail app with a message to support: the subject, and the person's name, email, phone and id in the body.
Future<void> _openHelpDesk(BuildContext context, WidgetRef ref) async {
  final desk = ref.read(helpDeskProvider);
  if (desk == null) return;
  final user = ref.read(authProvider).user;
  final s = ref.read(settingsProvider).s;
  final device = await desk.deviceInfo();
  final body = [
    '',
    '',
    s.helpWriteAbove,
    '',
    '${s.helpName}: ${user?.displayName ?? '-'}',
    '${s.helpEmail}: ${user?.email ?? '-'}',
    '${s.helpDevice}: $device',
    '${s.helpUserId}: ${user?.id ?? '-'}',
  ].join('\n');
  final ok = await desk.compose(subject: s.helpSubject, body: body);
  if (!ok) ref.read(toasterProvider).info(ref.read(settingsProvider).s.helpNoMail, key: const ValueKey('help-no-mail'), duration: const Duration(seconds: 6));
}
