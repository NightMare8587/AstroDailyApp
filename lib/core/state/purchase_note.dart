import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/billing.dart';
import 'providers.dart';

/// A purchase begun on this phone that has not been counted yet (analytics and Meta). The payment can go through without
/// the app hearing the answer, so what is needed to count it is saved before the store opens.
class PurchaseNote {
  const PurchaseNote({
    required this.userId,
    required this.plan,
    required this.trial,
    required this.provider,
    required this.params,
    required this.startedAt,
    this.amount,
    this.currency,
    this.formattedPrice,
    this.shownPrice,
    this.closedAt,
  });

  final String userId, plan, provider;
  final bool trial;
  final double? amount;
  final String? currency;
  final String? formattedPrice;
  final RenewalPrice? shownPrice; // the recurring price Play showed, for the server's renewal display
  final Map<String, Object> params; // plan, source and whatever else goes with the events
  final DateTime startedAt;
  final DateTime? closedAt; // the payment sheet was closed or failed: it may still have paid

  String get id => '${startedAt.microsecondsSinceEpoch}';

  PurchaseNote closed(DateTime at) => PurchaseNote(
      userId: userId, plan: plan, trial: trial, provider: provider, params: params, startedAt: startedAt, amount: amount, currency: currency, formattedPrice: formattedPrice, shownPrice: shownPrice, closedAt: at);

  Map<String, Object?> toJson() => {
        'user': userId,
        'plan': plan,
        'trial': trial,
        'provider': provider,
        'params': params,
        'amount': amount,
        'currency': currency,
        'formatted_price': formattedPrice,
        'shown_price': shownPrice == null
            ? null
            : {'amount_micros': shownPrice!.amountMicros, 'currency': shownPrice!.currency},
        'at': startedAt.toIso8601String(),
        'closed': closedAt?.toIso8601String(),
      };

  static PurchaseNote fromJson(Map<String, dynamic> j) => PurchaseNote(
        userId: j['user'] as String,
        plan: j['plan'] as String,
        trial: j['trial'] as bool,
        provider: j['provider'] as String,
        params: (j['params'] as Map).cast<String, Object>(),
        amount: (j['amount'] as num?)?.toDouble(),
        currency: j['currency'] as String?,
        formattedPrice: j['formatted_price'] as String?,
        shownPrice: RenewalPrice.tryParse(j['shown_price']),
        startedAt: DateTime.parse(j['at'] as String),
        closedAt: j['closed'] == null ? null : DateTime.parse(j['closed'] as String),
      );
}

/// The notes on this phone. Usually none or one; a second try before the first was settled adds another, and only one
/// of them is ever counted.
class PurchaseNotes {
  PurchaseNotes(this._prefs, this._clock);

  static const keep = Duration(hours: 48);
  static const keepClosed = Duration(hours: 1); // how long a closed sheet may still turn out to have paid
  static const _key = 'purchase_notes';

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  List<PurchaseNote> _read() {
    try {
      final now = _clock();
      return [
        for (final j in jsonDecode(_prefs.getString(_key) ?? '[]') as List) PurchaseNote.fromJson(j as Map<String, dynamic>),
      ].where((n) => now.difference(n.startedAt) < keep).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<PurchaseNote> notes) =>
      notes.isEmpty ? _prefs.remove(_key) : _prefs.setString(_key, jsonEncode([for (final n in notes) n.toJson()]));

  bool pendingFor(String userId) => _read().any((n) => n.userId == userId);

  /// The shown price to send on recovery after a restart, only when every Google note
  /// for this person is for the same plan and has the same shown price.
  RenewalPrice? sharedShownPrice(String userId) {
    RenewalPrice? price;
    String? plan;
    var seen = false;
    for (final n in _read()) {
      if (n.userId != userId || n.provider != 'google') continue;
      final p = n.shownPrice;
      if (p == null) return null;
      if (!seen) {
        seen = true;
        plan = n.plan;
        price = p;
      } else if (n.plan != plan ||
          p.amountMicros != price!.amountMicros ||
          p.currency != price.currency) {
        return null;
      }
    }
    return seen ? price : null;
  }

  Future<void> add(PurchaseNote note) => _write([..._read(), note]);

  /// Forgets the newest note with this id: the try that has just been refused.
  Future<void> discard(String id) {
    final notes = _read();
    final i = notes.lastIndexWhere((n) => n.id == id);
    if (i >= 0) notes.removeAt(i);
    return _write(notes);
  }

  Future<void> markClosed(String id) => _write([for (final n in _read()) n.id == id ? n.closed(_clock()) : n]);

  Future<void> clear() => _prefs.remove(_key);

  /// What the server's answer for [userId] means for the notes: the one to count now, if any. It is removed before it
  /// is returned (with every other note of theirs once Premium), so it can never be counted twice.
  Future<PurchaseNote?> take(String userId, Subscription sub) async {
    final all = _read();
    final mine = all.where((n) => n.userId == userId).toList();
    if (mine.isEmpty) return null;
    if (!sub.premium) {
      final now = _clock();
      await _write(all.where((n) => n.userId != userId || n.closedAt == null || now.difference(n.closedAt!) < keepClosed).toList());
      return null;
    }
    final match = mine.where((n) => n.plan == sub.plan && n.trial == sub.trial).lastOrNull;
    await _write(all.where((n) => n.userId != userId).toList()); // one that does not match is dropped, not counted
    return match;
  }
}

final purchaseClockProvider = Provider<DateTime Function()>((_) => DateTime.now);
final purchaseNotesProvider = Provider<PurchaseNotes>(
  (ref) => PurchaseNotes(ref.watch(sharedPreferencesProvider), ref.watch(purchaseClockProvider)),
);
