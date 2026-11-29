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
final storeProvider = Provider.family<Store?, String>((ref, provider) => provider == 'fake' ? FakeStore() : null);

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
    state = AsyncData(await ref.read(apiClientProvider).buy(plan.id, token));
    _unlocked();
    return true;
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
