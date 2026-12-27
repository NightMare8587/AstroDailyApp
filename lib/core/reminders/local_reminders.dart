import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../analytics/analytics.dart';
import '../i18n/strings.dart';
import '../state/providers.dart';

/// One-off reminders that the phone itself fires at a set time ("your good time opens in 15 minutes"). They need no
/// server: the person taps "Remind me" and the phone remembers.
abstract class LocalReminders {
  /// Plans the reminder. False when the phone does not allow notifications (nothing is planned then).
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    String? body,
    String? payload,
    bool requestPermission = true,
  });
  Future<void> cancel(int id);

  /// Updates the channel name and description after a language change.
  Future<void> refreshChannel();

  /// Payloads from notification taps while running.
  Stream<String> get selectedPayloads;

  /// Payload that cold-started the app from a notification tap, if any (returned once).
  Future<String?> takeInitialPayload();
}

class PhoneReminders implements LocalReminders {
  PhoneReminders(this._reportPermission, this._strings);

  final void Function(bool granted) _reportPermission;
  final Strings Function() _strings;
  static const _channelId = 'reminders';
  final _plugin = FlutterLocalNotificationsPlugin();
  final _selected = StreamController<String>.broadcast();
  bool _initialTaken = false;
  Future<void>? _ready;

  Future<void> _init() => _ready ??= () async {
        tzdata.initializeTimeZones();
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@drawable/ic_notification'),
          ),
          onDidReceiveNotificationResponse: (details) {
            final p = details.payload;
            if (p != null && p.isNotEmpty) _selected.add(p);
          },
        );
      }();

  @override
  Stream<String> get selectedPayloads => _selected.stream;

  @override
  Future<String?> takeInitialPayload() async {
    if (kIsWeb || _initialTaken) return null;
    _initialTaken = true;
    await _init();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final p = details?.notificationResponse?.payload;
    return (p == null || p.isEmpty) ? null : p;
  }

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String title,
    String? body,
    String? payload,
    bool requestPermission = true,
  }) async {
    if (kIsWeb || at.isBefore(DateTime.now())) return false;
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    var allowed = await android?.areNotificationsEnabled() ?? true;
    if (!allowed && requestPermission) {
      allowed = await android?.requestNotificationsPermission() ?? false;
      _reportPermission(allowed);
    }
    if (!allowed) return false;
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      payload: payload,
      // One moment in time, so UTC is as exact as the phone's own zone.
      scheduledDate: tz.TZDateTime.from(at, tz.UTC),
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _strings().remindersChannel,
          channelDescription: _strings().remindersChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
        ),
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

  @override
  Future<void> refreshChannel() async {
    if (kIsWeb) return;
    await _init();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    final s = _strings();
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        s.remindersChannel,
        description: s.remindersChannelDescription,
        importance: Importance.high,
      ),
    );
  }
}

final localRemindersProvider = Provider<LocalReminders>(
  (ref) => PhoneReminders(
    ref.watch(reportNotificationPermissionProvider),
    () => ref.read(settingsProvider).s,
  ),
);

/// Known server window labels in both languages, so a reminder set in one language can be refreshed in the other.
const _windowLabelHi = {
  'Amrit': 'अमृत',
  'Abhijit Muhurat': 'अभिजीत मुहूर्त',
  'Shubh': 'शुभ',
  'Labh': 'लाभ',
  'Char': 'चर',
  'Rahu Kaal': 'राहु काल',
  'Kaal': 'काल',
  'Rog': 'रोग',
  'Udveg': 'उद्वेग',
};

({String en, String hi}) windowLabelPair(String label) {
  if (_windowLabelHi.containsKey(label)) {
    return (en: label, hi: _windowLabelHi[label]!);
  }
  for (final e in _windowLabelHi.entries) {
    if (e.value == label) return (en: e.key, hi: e.value);
  }
  return (en: label, hi: label);
}

/// Which reminders the person has set, kept on the phone: id to the moment it fires. A reminder counts as set until
/// that moment has passed.
class ReminderBook extends Notifier<Map<int, int>> {
  static const _key = 'set_reminders';
  static const _itemsKey = 'reminder_items';
  var _items = <String, dynamic>{};

  @override
  Map<int, int> build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    _items = {};
    final raw = prefs.getString(_itemsKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _items = {for (final e in decoded.entries) e.key.toString(): e.value};
        }
      } catch (_) {}
    }
    ref.listen(settingsProvider.select((s) => s.lang), (previous, next) {
      if (previous != null && previous != next) {
        unawaited(_refreshLanguage(next));
      }
    });
    final rawTimes = prefs.getStringList(_key) ?? const [];
    final now = DateTime.now().millisecondsSinceEpoch;
    return {
      for (final e in rawTimes)
        if (int.tryParse(e.split(':').first) case final id?
            when (int.tryParse(e.split(':').last) ?? 0) > now)
          id: int.parse(e.split(':').last),
    };
  }

  bool isSet(int id) => (state[id] ?? 0) > DateTime.now().millisecondsSinceEpoch;

  /// Plans the reminder and remembers it. False when the phone refused.
  Future<bool> set({
    required String kind,
    required int id,
    required DateTime at,
    required String title,
    String? body,
    String? titleEn,
    String? titleHi,
  }) async {
    final ok = await ref
        .read(localRemindersProvider)
        .schedule(id: id, at: at, title: title, body: body);
    if (!ok) return false;
    state = {...state, id: at.millisecondsSinceEpoch};
    _items[id.toString()] = {
      'at': at.millisecondsSinceEpoch,
      'kind': kind,
      'titleEn': titleEn ?? title,
      'titleHi': titleHi ?? title,
      'body': body,
    };
    await _save();
    ref.read(analyticsProvider).event(AnalyticsEvent.reminderSet, {'kind': kind});
    return true;
  }

  Future<void> _save() async {
    final prefs = ref.read(sharedPreferencesProvider);
    _items.removeWhere((key, _) => !state.containsKey(int.tryParse(key)));
    await prefs.setStringList(_key, [
      for (final e in state.entries) '${e.key}:${e.value}',
    ]);
    await prefs.setString(_itemsKey, jsonEncode(_items));
  }

  /// Re-plans active reminders in the new language and updates the shared notification channel's name.
  Future<void> _refreshLanguage(String lang) async {
    final reminders = ref.read(localRemindersProvider);
    final s = Strings(lang);
    try {
      await reminders.refreshChannel();
    } catch (_) {}
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final entry in _items.entries) {
      final item = entry.value;
      if (item is! Map) continue;
      final id = int.tryParse(entry.key);
      final atMs = (item['at'] as num?)?.toInt();
      if (id == null || atMs == null || atMs <= now) continue;
      final base = lang == 'hi' ? item['titleHi'] : item['titleEn'];
      if (base is! String) continue;
      final title = item['kind'] == 'sky'
          ? s.skySoonTitle(base)
          : s.windowSoonTitle(base);
      try {
        await reminders.schedule(
          id: id,
          at: DateTime.fromMillisecondsSinceEpoch(atMs),
          title: title,
          body: item['body'] as String?,
        );
      } catch (_) {}
    }
  }
}

final reminderBookProvider = NotifierProvider<ReminderBook, Map<int, int>>(ReminderBook.new);
