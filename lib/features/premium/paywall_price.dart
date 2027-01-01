import 'package:intl/intl.dart';

import '../../core/billing/store.dart';
import '../../core/api/billing.dart';

/// Display text and any analytics fields that can be read from a store price.
class PaywallPrice {
  const PaywallPrice(this.text, this.amount, this.currency, {this.shownPrice});

  final RenewalPrice? shownPrice;

  factory PaywallPrice.fake(int priceInr) =>
      PaywallPrice('₹$priceInr', priceInr.toDouble(), 'INR');

  static PaywallPrice? fromPlay(StoreOffer? offer) {
    if (offer == null || offer.price.trim().isEmpty) return null;
    final label = offer.price.trim();
    final number = _priceNumber.firstMatch(label);
    final text = number == null
        ? label
        : '${label.substring(0, number.start)}${
            number.group(0)!.replaceFirst(RegExp(r'[.,]0{1,2}$'), '')
          }${label.substring(number.end)}';
    final amount = offer.amount;
    final code = offer.currencyCode;
    if (amount != null &&
        amount.isFinite &&
        amount > 0 &&
        code != null &&
        _currencyCode.hasMatch(code)) {
      final micros = offer.amountMicros;
      return PaywallPrice(text, amount, code,
        shownPrice: micros != null && micros > 0 ? RenewalPrice(amountMicros: micros, currency: code) : null,
      );
    }
    final currencyText = number == null
        ? ''
        : (label.substring(0, number.start) + label.substring(number.end))
              .trim();
    final currency = switch (currencyText) {
      '₹' || 'INR' => 'INR',
      '€' || 'EUR' => 'EUR',
      '£' || 'GBP' => 'GBP',
      r'US$' || 'USD' => 'USD',
      r'CA$' || 'CAD' => 'CAD',
      r'A$' || 'AUD' => 'AUD',
      _ when _currencyCode.hasMatch(currencyText) => currencyText,
      _ => null,
    };
    return PaywallPrice(
      text,
      priceNumber(label),
      code != null && _currencyCode.hasMatch(code) ? code : currency,
    );
  }

  final String text;
  final double? amount;
  final String? currency;

  Map<String, Object> get analytics {
    final amount = this.amount;
    final currency = this.currency;
    if (amount == null || currency == null) return const {};
    return {'value': amount, 'currency': currency};
  }

  String? perMonth(String lang) {
    final amount = this.amount;
    final currency = this.currency;
    if (amount == null || currency == null) return null;
    if (currency == 'INR') {
      return NumberFormat.simpleCurrency(
        locale: lang,
        name: currency,
        decimalDigits: 0,
      ).format(amount / 12);
    }
    // With the decimals the currency uses, and the store's own way of writing it ("CA$", "AED ").
    final digits = NumberFormat.simpleCurrency(name: currency).decimalDigits ?? 2;
    final number = NumberFormat.decimalPatternDigits(
      locale: lang,
      decimalDigits: digits,
    ).format(amount / 12);
    return text.replaceFirst(_priceNumber, number);
  }
}

// Preserve the store's display string. Parse only for comparisons and analytics.
final _currencyCode = RegExp(r'^[A-Z]{3}$');
final _priceNumber = RegExp(r'\d[\d.,\u00a0\u202f ]*\d|\d');

double? priceNumber(String? text) {
  final match = _priceNumber.firstMatch(text ?? '')?.group(0);
  if (match == null) return null;
  var number = match.replaceAll(RegExp(r'\s|\u00a0|\u202f'), '');
  final lastSeparator = number.lastIndexOf(RegExp(r'[.,]'));
  if (lastSeparator >= 0 && number.length - lastSeparator - 1 <= 2) {
    final whole = number
        .substring(0, lastSeparator)
        .replaceAll(RegExp(r'[.,]'), '');
    number = '$whole.${number.substring(lastSeparator + 1)}';
  } else {
    number = number.replaceAll(RegExp(r'[.,]'), '');
  }
  final amount = double.tryParse(number);
  return amount != null && amount.isFinite && amount > 0 ? amount : null;
}
