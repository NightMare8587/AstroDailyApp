import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/state/providers.dart';
import 'core/widget/widget_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  if (!kIsWeb && Platform.isAndroid) await WidgetBackground.initialize(); // the widget's background refresh
  if (!kIsWeb && Platform.isAndroid) {
    await JustAudioBackground.init(androidNotificationChannelId: 'com.consumers.astrodaily.sounds', androidNotificationChannelName: 'Sounds', androidNotificationIcon: 'drawable/ic_notification');
  }
  final prefs = await SharedPreferences.getInstance();
  runApp(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const AstroDailyApp(),
  ));
}
