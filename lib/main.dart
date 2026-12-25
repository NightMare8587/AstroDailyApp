import 'dart:io' show Platform;
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/i18n/strings.dart';
import 'core/state/providers.dart';
import 'core/widget/widget_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  final prefs = await SharedPreferences.getInstance();
  final lang = Strings.supported.contains(prefs.getString('lang')) ? prefs.getString('lang')! : 'en';
  if (!kIsWeb && Platform.isAndroid) await WidgetBackground.initialize(); // the widget's background refresh
  if (!kIsWeb && Platform.isAndroid) {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.consumers.astrodaily.sounds',
      androidNotificationChannelName: Strings(lang).sounds,
      androidNotificationIcon: 'drawable/ic_notification',
    );
  }
  if (!kIsWeb && Platform.isAndroid) await _startCrashReports();
  runApp(ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const AstroDailyApp(),
  ));
}

/// Starts Firebase and sends unhandled errors to Crashlytics. Nothing is collected until the app turns collection on
/// (after sign-in, see AstroDailyApp), and a failure here never stops the app from opening.
Future<void> _startCrashReports() async {
  try {
    await Firebase.initializeApp();
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (_) {}
}
