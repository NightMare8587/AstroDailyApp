import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../analytics/analytics.dart';
import '../api/api_client.dart';
import '../api/billing.dart';
import '../billing/razorpay_store.dart';
import '../billing/store.dart';
import '../sound/sounds.dart';
import 'auth.dart';
import 'chart.dart';
import 'decision.dart';
import 'providers.dart';
import 'purchase_note.dart';

/// The plans on sale and which store is in use.
String trialPriceKey(String? account, DateTime? expiry) =>
    'play_trial_price_${account}_${expiry?.millisecondsSinceEpoch}';

final plansProvider = FutureProvider.autoDispose<Plans>(retry: (_, _) => null, (ref) => ref.watch(apiClientProvider).plans());

/// The store for a provider name from the server. Null while there is none (nothing can be bought yet).
final storeProvider = Provider.family<Store?, String>((ref, provider) => switch (provider) {
      'fake' => FakeStore(),
      'google' => GooglePlayStore(),
      'razorpay' => RazorpayStore(ref.watch(apiClientProvider), ref.watch(sharedPreferencesProvider)),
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

/// How a purchase ended. [alreadyPremium]: nothing was bought now, an earlier payment had already gone through.
enum BuyResult { bought, cancelled, alreadyPremium }

/// What the server says this person has. Free until the server says otherwise.
class SubscriptionController extends AsyncNotifier<Subscription> {
  @override
  Future<Subscription> build() async {
    final auth = ref.watch(authProvider);
    if (!auth.signedIn) return Subscription.free;
    final sub = await ref.read(apiClientProvider).subscription();
    await _count(sub, auth.user?.id);
    return sub;
  }

  /// Every answer from the server comes through here: a purchase begun on this phone is counted the first time its
  /// Premium is seen, however that happens.
  Future<void> _count(Subscription sub, String? userId) async {
    try {
      final user = ref.read(authProvider).user;
      if (userId == null || user == null || user.id != userId || !user.consented) return;
      final analytics = ref.read(analyticsProvider);
      final note = await ref.read(purchaseNotesProvider).take(userId, sub);
      if (note == null) return;
      final amount = note.amount, currency = note.currency;
      final known = amount != null && currency != null; // without a currency the price means nothing
      if (note.trial) {
        if (note.formattedPrice case final String price when note.provider == 'google') {
          ref.read(sharedPreferencesProvider).setString(trialPriceKey(userId, sub.expiresAt), price).ignore();
        }
        analytics.event(AnalyticsEvent.trialStart, note.params);
        // Only real trials: the test store must not teach Meta's ads anything.
        if (note.provider != 'fake') analytics.metaTrialStarted(price: known ? amount : null, currency: known ? currency : null);
      } else {
        analytics.event(AnalyticsEvent.purchase, {...note.params, if (known) ...{'value': amount, 'currency': currency}});
      }
    } catch (_) {} // counting must never get in the way of a purchase
  }

  /// Asks the server again while a purchase begun here is still uncounted: the payment may have gone through without
  /// the app hearing of it.
  Future<void> checkPending() async {
    try {
      final who = ref.read(authProvider).user?.id;
      if (who == null || !ref.read(purchaseNotesProvider).pendingFor(who)) return;
      final sub = await ref.read(apiClientProvider).subscription();
      if (ref.read(authProvider).user?.id != who) return;
      final opened = sub.premium && !(state.value?.premium ?? false);
      state = AsyncData(sub);
      await _count(sub, who);
      if (opened) _unlocked();
    } catch (_) {} // offline: the next resume or launch asks again
  }

  /// Buys [plan] through [store]. Throws if the server refuses.
  /// [provider], [amount], [currency] and [params] are kept with the purchase so it can be counted later.
  Future<BuyResult> buy(
    Plan plan,
    Store store, {
    required bool trial,
    required Future<bool> Function() confirm,
    required String provider,
    double? amount,
    String? currency,
    String? formattedPrice,
    RenewalPrice? shownPrice,
    int? shownTrialDays,
    Map<String, Object> params = const {},
  }) async {
    final who = ref.read(authProvider).user?.id;
    final notes = ref.read(purchaseNotesProvider);
    PurchaseNote? note;
    // Someone known to be Premium already is not starting a purchase that could be counted.
    if (who != null && !(state.hasValue && !state.isLoading && state.requireValue.premium)) {
      note = PurchaseNote(
          userId: who, plan: plan.id, trial: trial, provider: provider, amount: amount, currency: currency, formattedPrice: formattedPrice,
          shownPrice: provider == 'google' ? shownPrice : null, params: params,
          startedAt: ref.read(purchaseClockProvider)());
      await notes.add(note);
    }
    final String? answer;
    try {
      answer = store is GooglePlayStore
          ? await store.purchase(plan, trial: trial, confirm: confirm, shownPrice: shownPrice, shownTrialDays: shownTrialDays)
          : await store.purchase(plan, trial: trial, confirm: confirm);
    } on ApiException catch (e) {
      if (note != null) {
        // 409: nothing was paid by this try. An earlier one, if there was one, still has its own note.
        await (e.status == 409 ? notes.discard(note.id) : notes.markClosed(note.id));
      }
      // An earlier payment went through and only this phone never heard (the connection dropped): open Premium.
      if (e.status == 409 && await _alreadyPremium()) return BuyResult.alreadyPremium;
      rethrow;
    } catch (_) {
      if (note != null) await notes.markClosed(note.id);
      rethrow;
    }
    if (answer == null) {
      if (note != null) await notes.markClosed(note.id);
      return BuyResult.cancelled;
    }
    final token = answer;
    final prefs = ref.read(sharedPreferencesProvider);
    prefs.setString(_owedKey, ref.read(authProvider).user?.id ?? '').ignore();
    final paid = await ref.read(apiClientProvider).buy(
      plan.id, token, shownPrice: provider == 'google' ? shownPrice : null,
    );
    state = AsyncData(paid);
    await _count(paid, who);
    _unlocked(); // the server has it, and that alone decides: the store is told next and cannot undo it
    unawaited(() async {
      try {
        await store.complete(token);
        await prefs.remove(_owedKey);
      } catch (_) {} // [recover] finishes it the next time the app opens
    }());
    return BuyResult.bought;
  }

  Future<bool> _alreadyPremium() async {
    final who = ref.read(authProvider).user?.id;
    final sub = await ref.read(apiClientProvider).subscription();
    state = AsyncData(sub);
    await _count(sub, who);
    if (sub.premium) _unlocked();
    return sub.premium;
  }

  static const _owedKey = 'purchase_unfinished'; // whose purchase the server or the store has yet to be told about

  /// This person's last purchase was not finished: hand it over again even though they may already have Premium.
  static bool owed(SharedPreferences prefs, String? userId) => userId != null && prefs.getString(_owedKey) == userId;

  Future<void>? _recovering;

  /// Hands the server any purchase the store has that it may not know about (the app closed right after paying).
  /// Quiet: a person who is not owed anything sees nothing.
  Future<void> recover(List<Store> stores) => _recovering ??= _recover(stores).whenComplete(() => _recovering = null);

  Future<void> _recover(List<Store> stores) async {
    final who = ref.read(authProvider).user?.id;
    try {
      var left = false;
      final unfinished = <(Store, String)>[];
      for (final store in stores) {
        try {
          for (final token in await store.unfinished()) {
            unfinished.add((store, token));
          }
        } catch (_) {
          left = true; // one store not answering must not hide what another one has
        }
      }
      for (final (store, token) in unfinished) {
        if (ref.read(authProvider).user?.id != who) return; // signed out, or someone else, while the store answered
        try {
          final shownPrice = ref
              .read(purchaseNotesProvider)
              .sharedShownPrice(who ?? '');
          final sub = await ref.read(apiClientProvider).buy(
            null,
            token,
            shownPrice: shownPrice,
          );
          if (ref.read(authProvider).user?.id != who) return;
          state = AsyncData(sub);
          await _count(sub, who);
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
    if (ref.read(authProvider).user?.openStart == true) ref.invalidate(decisionProvider);
    ref.invalidate(cardProvider);
    ref.invalidate(dailyTextProvider);
    ref.invalidate(planetCardsProvider);
    ref.invalidate(calendarProvider);
    ref.invalidate(dateCheckProvider);
    ref.invalidate(soundTracksProvider);
  }
}

final subscriptionProvider = AsyncNotifierProvider<SubscriptionController, Subscription>(SubscriptionController.new);

/// True or false once the server has answered; null while it has not (or could not be reached), so nothing is shown
/// as locked on a guess.
final isPremiumProvider = Provider<bool?>((ref) => ref.watch(subscriptionProvider).value?.premium);
