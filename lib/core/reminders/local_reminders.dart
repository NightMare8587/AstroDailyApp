import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../analytics/analytics.dart';
import '../state/providers.dart';

/// One-off reminders that the phone itself fires at a set time ("your good time opens in 15 minutes"). They need no
/// server: the person taps "Remind me" and the phone remembers.
abstract class LocalReminders {
  /// Plans the reminder. False when the phone does not allow notifications (nothing is planned then).
  Future<bool> schedule({required int id, required DateTime at, required String title, String? body});
  Future<void> cancel(int id);
}

class PhoneReminders implements LocalReminders {
  PhoneReminders(this._reportPermission);

  final void Function(bool granted) _reportPermission;
  static const _channelId = 'reminders';
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
        tzdata.initializeTimeZones();
        await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@drawable/ic_notification')));
      }();

  @override
  Future<bool> schedule({required int id, required DateTime at, required String title, String? body}) async {
    if (kIsWeb || at.isBefore(DateTime.now())) return false;
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    var allowed = await android?.areNotificationsEnabled() ?? true;
    if (!allowed) {
      allowed = await android?.requestNotificationsPermission() ?? false;
      _reportPermission(allowed);
    }
    if (!allowed) return false;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      // One moment in time, so UTC is as exact as the phone's own zone.
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(_channelId, 'Reminders', channelDescription: 'Good times and sky events you asked to be reminded of', importance: Importance.high, priority: Priority.high),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  @override
  Future<void> cancel(int id) async {
    await _init();
    await _plugin.cancel(id: id);
  }
}

final localRemindersProvider = Provider<LocalReminders>(
  (ref) => PhoneReminders(ref.watch(reportNotificationPermissionProvider)),
);

/// Which reminders the person has set, kept on the phone: id to the moment it fires. A reminder counts as set until
/// that moment has passed.
class ReminderBook extends Notifier<Map<int, int>> {
  static const _key = 'set_reminders';

  @override
  Map<int, int> build() {
    final raw = ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const [];
    final now = DateTime.now().millisecondsSinceEpoch;
    return {
      for (final e in raw)
        if (int.tryParse(e.split(':').first) case final id? when (int.tryParse(e.split(':').last) ?? 0) > now) id: int.parse(e.split(':').last),
    };
  }

  bool isSet(int id) => (state[id] ?? 0) > DateTime.now().millisecondsSinceEpoch;

  /// Plans the reminder and remembers it. False when the phone refused.
  Future<bool> set({required String kind, required int id, required DateTime at, required String title, String? body}) async {
    final ok = await ref.read(localRemindersProvider).schedule(id: id, at: at, title: title, body: body);
    if (!ok) return false;
    state = {...state, id: at.millisecondsSinceEpoch};
    await _save();
    ref.read(analyticsProvider).event(AnalyticsEvent.reminderSet, {'kind': kind});
    return true;
  }

  Future<void> _save() => ref.read(sharedPreferencesProvider).setStringList(_key, [for (final e in state.entries) '${e.key}:${e.value}']);
}

final reminderBookProvider = NotifierProvider<ReminderBook, Map<int, int>>(ReminderBook.new);
