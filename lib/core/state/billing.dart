import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/billing.dart';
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
      _ => null,
    });

/// The store's own prices by plan id (Google Play shows these, not our record). Empty if there are none or they cannot be read.
final storePricesProvider = FutureProvider.autoDispose.family<Map<String, String>, String>((ref, provider) async {
  final store = ref.watch(storeProvider(provider));
  if (store == null) return const {};
  try {
    return await store.prices();
  } catch (_) {
    return const {};
  }
});

/// What the server says this person has. Free until the server says otherwise.
class SubscriptionController extends AsyncNotifier<Subscription> {
  @override
  Future<Subscription> build() async {
    if (!ref.watch(authProvider).signedIn) return Subscription.free;
    final sub = await ref.read(apiClientProvider).subscription();
    ref.read(analyticsProvider).userProperty('premium', sub.premium ? 'true' : 'false');
    return sub;
  }

  /// Buys [plan] through [store]. Returns false if the person backed out. Throws if the server refuses.
  Future<bool> buy(Plan plan, Store store, {required bool trial, required Future<bool> Function() confirm}) async {
    final token = await store.purchase(plan, trial: trial, confirm: confirm);
    if (token == null) return false;
    state = AsyncData(await ref.read(apiClientProvider).buy(plan.id, token));
    ref.read(analyticsProvider).userProperty('premium', 'true');
    await store.complete(token); // the server has it: now tell the store the purchase is finished
    _unlocked();
    return true;
  }

  /// Hands the server any purchase the store has that it may not know about (the app closed right after paying).
  /// Quiet: a person who is not owed anything sees nothing.
  Future<void> recover(Store store) async {
    try {
      for (final token in await store.unfinished()) {
        state = AsyncData(await ref.read(apiClientProvider).buy(null, token));
        await store.complete(token);
        _unlocked();
      }
    } catch (_) {}
  }

  Future<void> fakeCancel() async => state = AsyncData(await ref.read(apiClientProvider).fakeCancel());

  Future<void> fakeExpire() async {
    state = AsyncData(await ref.read(apiClientProvider).fakeExpire());
    _unlocked();
  }

  /// What is open to a person changed: ask again for everything that depends on it.
  void _unlocked() {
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
