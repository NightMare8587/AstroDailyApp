import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/analytics/user_properties.dart';
import 'core/state/providers.dart';
import 'core/toast.dart';
import 'core/theme/theme.dart';
import 'features/shell/root.dart';
import 'features/shell/update_gate.dart';

class AstroDailyApp extends ConsumerWidget {
  const AstroDailyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(settingsProvider.select((s) => s.lang));
    // Analytics and crash reports run only for someone who has signed in and agreed to the terms.
    ref.watch(analyticsSessionProvider);
    ref.watch(analyticsUserPropertiesProvider);
    return UpdateGate(child: MaterialApp(
      title: 'AstroDaily',
      scaffoldMessengerKey: ref.watch(toasterProvider).messengerKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      darkTheme: buildTheme(),
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('hi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => UpdateCover(child: child!),
      home: const Root(),
    ));
  }
}
