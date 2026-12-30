import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/billing.dart';
import '../billing/razorpay_store.dart';
import '../billing/store.dart';
import '../sound/sounds.dart';
import 'auth.dart';
import 'chart.dart';
import 'providers.dart';

/// The plans on sale and which store is in use.
final plansProvider = FutureProvider.autoDispose<Plans>(retry: (_, _) => null, (ref) => ref.watch(apiClientProvider).plans());

/// The store for a provider name from the server. Null while there is none (nothing can be bought yet).
final storeProvider = Provider.family<Store?, String>((ref, provider) => switch (provider) {
      'fake' => FakeStore(),
      'google' => GooglePlayStore(),
      'razorpay' => RazorpayStore(ref.watch(apiClientProvider)),
      _ => null,
    });

/// The store's own prices and eligible trials by plan id. Empty if they cannot be read.
final storeOffersProvider = FutureProvider.autoDispose.family<Map<String, StoreOffer>, String>((ref, provider) async {
  final store = ref.watch(storeProvider(provider));
  if (store == null) return const {};
  try {
    return await store.offers();
  } catch (_) {
    return const {};
  }
});

/// What the server says this person has. Free until the server says otherwise.
class SubscriptionController extends AsyncNotifier<Subscription> {
  @override
  Future<Subscription> build() async {
    if (!ref.watch(authProvider).signedIn) return Subscription.free;
    return ref.read(apiClientProvider).subscription();
  }

  /// Buys [plan] through [store]. Returns false if the person backed out. Throws if the server refuses.
  Future<bool> buy(Plan plan, Store store, {required bool trial, required Future<bool> Function() confirm}) async {
    final token = await store.purchase(plan, trial: trial, confirm: confirm);
    if (token == null) return false;
    final prefs = ref.read(sharedPreferencesProvider);
    prefs.setString(_owedKey, ref.read(authProvider).user?.id ?? '').ignore();
    state = AsyncData(await ref.read(apiClientProvider).buy(plan.id, token));
    _unlocked(); // the server has it, and that alone decides: the store is told next and cannot undo it
    unawaited(() async {
      try {
        await store.complete(token);
        await prefs.remove(_owedKey);
      } catch (_) {} // [recover] finishes it the next time the app opens
    }());
    return true;
  }

  static const _owedKey = 'purchase_unfinished'; // whose purchase the server or the store has yet to be told about

  /// This person's last purchase was not finished: hand it over again even though they may already have Premium.
  static bool owed(SharedPreferences prefs, String? userId) => userId != null && prefs.getString(_owedKey) == userId;

  Future<void>? _recovering;

  /// Hands the server any purchase the store has that it may not know about (the app closed right after paying).
  /// Quiet: a person who is not owed anything sees nothing.
  Future<void> recover(Store store) => _recovering ??= _recover(store).whenComplete(() => _recovering = null);

  Future<void> _recover(Store store) async {
    final who = ref.read(authProvider).user?.id;
    try {
      var left = false;
      for (final token in await store.unfinished()) {
        if (ref.read(authProvider).user?.id != who) return; // signed out, or someone else, while the store answered
        try {
          final sub = await ref.read(apiClientProvider).buy(null, token);
          if (ref.read(authProvider).user?.id != who) return;
          state = AsyncData(sub);
          _unlocked();
          await store.complete(token);
        } catch (e) {
          // 409: it is another account's, so there is nothing to try again for this one.
          if (e is! ApiException || e.status != 409) left = true;
        }
      }
      final prefs = ref.read(sharedPreferencesProvider);
      if (!left && owed(prefs, who)) await prefs.remove(_owedKey);
    } catch (_) {}
  }

  Future<void> cancelAutopay() async => state = AsyncData(await ref.read(apiClientProvider).cancelAutopay());

  Future<void> fakeCancel() async => state = AsyncData(await ref.read(apiClientProvider).fakeCancel());

  Future<void> fakeExpire() async {
    state = AsyncData(await ref.read(apiClientProvider).fakeExpire());
    _unlocked();
  }

  /// What is open to a person changed: ask again for everything that depends on it.
  void _unlocked() {
    ref.read(authProvider.notifier).setAccess(premium: state.value?.premium ?? false);
    ref.invalidate(cardProvider);
    ref.invalidate(dailyTextProvider);
    ref.invalidate(planetCardsProvider);
    ref.invalidate(calendarProvider);
    ref.invalidate(soundTracksProvider);
  }
}

final subscriptionProvider = AsyncNotifierProvider<SubscriptionController, Subscription>(SubscriptionController.new);

/// True or false once the server has answered; null while it has not (or could not be reached), so nothing is shown
/// as locked on a guess.
final isPremiumProvider = Provider<bool?>((ref) => ref.watch(subscriptionProvider).value?.premium);
