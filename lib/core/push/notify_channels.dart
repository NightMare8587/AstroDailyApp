import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../i18n/strings.dart';

/// One Android channel for each group of server messages, so a person can silence one group in the phone's settings.
/// The ids are the `channel_id` the server sends. Made at every start (and language change): a channel has to exist
/// before a message for it arrives, and making it again only updates its name.
Future<void> createNotifyChannels(Strings s) async {
  if (kIsWeb) return;
  try {
    final android = FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final (id, name) in [
      ('morning', s.channelMorning),
      ('evening', s.channelEvening),
      ('night', s.channelNight),
      ('fasts_worship', s.channelFasts),
      ('offers', s.channelOffers),
    ]) {
      await android?.createNotificationChannel(AndroidNotificationChannel(id, name, importance: Importance.defaultImportance));
    }
  } catch (_) {} // messages still arrive, in the phone's default channel
}
