import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analytics/analytics.dart';
import '../config.dart';
import '../state/auth.dart';
import '../state/billing.dart';
import '../state/providers.dart';

const quickAskChannel = MethodChannel('astrodaily/quick_ask');

final quickAskChannelProvider = Provider<MethodChannel?>(
  (ref) => !kIsWeb && Platform.isAndroid ? quickAskChannel : null,
);

final quickAskEnabledProvider = NotifierProvider<QuickAskEnabled, bool>(
  QuickAskEnabled.new,
);

class QuickAskEnabled extends Notifier<bool> {
  static const _key = 'quick_ask_enabled';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> set(bool enabled) async {
    if (state == enabled) return;
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_key, enabled);
    ref.read(analyticsProvider).event(AnalyticsEvent.quickAskToggled, {
      'on': enabled ? 1 : 0,
    });
  }
}

typedef AskToken = ({String token, DateTime expiresAt});

bool needsAskToken(int? issuedAt, int? expiresAt, DateTime now) {
  final ms = now.millisecondsSinceEpoch;
  return issuedAt == null ||
      expiresAt == null ||
      ms - issuedAt >= const Duration(days: 7).inMilliseconds ||
      expiresAt - ms <= const Duration(days: 1).inMilliseconds;
}

/// Syncs permission, account and language before handing the dedicated token to Android.
class QuickAskSync {
  QuickAskSync(this.channel, this.newToken, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final MethodChannel channel;
  final Future<AskToken> Function() newToken;
  final DateTime Function() _now;
  String? _owner;
  Future<AskToken>? _mint;
  int _generation = 0;

  Future<void> sync({
    required String? owner,
    required String lang,
    bool reopen = false,
    bool clearCap = false,
    bool enabled = true,
  }) async {
    final generation = ++_generation;
    if (owner != _owner) {
      _mint = null;
      _owner = owner;
    }
    try {
      if (owner == null || !enabled) {
        await channel.invokeMethod<void>(
          'clear',
          owner == null ? null : {'analyticsOwner': owner},
        );
        return;
      }
      final config = await channel.invokeMapMethod<String, int>('prepare', {
        'owner': owner,
        'lang': lang,
        'baseUrl': AppConfig.apiBaseUrl,
        'reopen': reopen,
        'clearCap': reopen || clearCap,
      });
      if (generation != _generation ||
          config == null ||
          !needsAskToken(config['issuedAt'], config['expiresAt'], _now())) {
        return;
      }
      final pending = _mint ??= newToken();
      final AskToken token;
      try {
        token = await pending;
      } finally {
        if (identical(_mint, pending)) _mint = null;
      }
      if (generation != _generation || !token.expiresAt.isAfter(_now())) return;
      await channel.invokeMethod<void>('install', {
        'owner': owner,
        'token': token.token,
        'expiresAt': token.expiresAt.millisecondsSinceEpoch,
      });
    } catch (_) {
      // Keep an existing valid token when offline. Try again the next time the app opens.
    }
  }
}

final quickAskSyncProvider = Provider<void Function({bool reopen})?>((ref) {
  final channel = ref.watch(quickAskChannelProvider);
  if (channel == null) return null;
  final sync = QuickAskSync(channel, ref.read(apiClientProvider).askToken);

  String? owner(AuthState auth) =>
      auth.signedIn && auth.user?.consented == true ? auth.user?.id : null;

  void update({bool reopen = false, bool clearCap = false}) {
    final auth = ref.read(authProvider);
    if (auth.status == AuthStatus.loading) return;
    unawaited(
      sync.sync(
        owner: owner(auth),
        enabled: ref.read(quickAskEnabledProvider) && !auth.locked,
        lang: ref.read(settingsProvider).lang,
        reopen: reopen,
        clearCap: clearCap,
      ),
    );
  }

  ref.listen(
    authProvider.select((a) => (a.status, owner(a), a.locked)),
    (_, _) => update(reopen: true),
    fireImmediately: true,
  );
  ref.listen(settingsProvider.select((s) => s.lang), (_, _) => update());
  ref.listen(quickAskEnabledProvider, (_, enabled) => update(reopen: enabled));
  // Keep the last known entitlement across loading and offline results.
  bool? lastPremium;
  ref.listen(isPremiumProvider, (_, premium) {
    if (premium == null || premium == lastPremium) return;
    lastPremium = premium;
    update(clearCap: true);
  }, fireImmediately: true);
  return ({bool reopen = false}) => update(reopen: reopen);
});

/// The worker can finish with no Flutter engine. Only the same consented account
/// can drain its counters, and Firebase only sees the event and fixed source.
Future<void> flushQuickAskAnalytics(
  WidgetRef ref,
  MethodChannel channel,
) async {
  final user = ref.read(authProvider).user;
  if (user?.consented != true) return;
  final owner = user?.id;
  try {
    final counts = await channel.invokeMapMethod<String, int>('takeAnalytics', {
      'owner': owner,
    });
    if (counts == null || !ref.context.mounted) return;
    if (ref.read(authProvider).user?.id != owner) return;
    final analytics = ref.read(analyticsProvider);
    for (var i = 0; i < (counts['sent'] ?? 0); i++) {
      analytics.event(AnalyticsEvent.askMessage, {'source': 'notification'});
    }
    for (var i = 0; i < (counts['limit'] ?? 0); i++) {
      analytics.event(AnalyticsEvent.askLimit, {'source': 'notification'});
      analytics.event(AnalyticsEvent.limitReached, {'source': 'notification'});
    }
  } on PlatformException {
    // A failed read leaves the worker's counters available on the next resume.
  } on MissingPluginException {
    // A Flutter test or an older native engine may not have the bridge.
  }
}
