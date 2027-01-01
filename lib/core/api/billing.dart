/// One plan on sale. The price shown here is the server's record (the fake store shows it); Google Play shows its own.
class Plan {
  const Plan({required this.id, required this.periodDays, required this.priceInr, required this.trialDays});
  final String id; // monthly | yearly
  final int periodDays;
  final int priceInr;
  final int trialDays;

  factory Plan.fromJson(Map<String, dynamic> j) =>
      Plan(id: j['id'] as String, periodDays: j['period_days'] as int, priceInr: j['price_inr'] as int, trialDays: j['trial_days'] as int);
}

/// The clip on the hard paywall, with its timed captions. Both come from the server, so they change without an app update.
class PaywallClip {
  const PaywallClip({required this.url, this.captions = const []});
  final Uri url;
  final List<({double from, double to, String text})> captions; // seconds

  String? captionAt(Duration position) {
    final at = position.inMilliseconds / 1000;
    for (final c in captions) {
      if (at >= c.from && at < c.to) return c.text;
    }
    return null;
  }

  /// Null when there is none, or it makes no sense: a clip must never cost the plans. An address starting with "/" is on
  /// the server itself, [base].
  static PaywallClip? tryParse(Object? j, String base) {
    try {
      final m = j as Map<String, dynamic>;
      final address = m['url'] as String;
      final url = Uri.parse(address.startsWith('/') ? '$base$address' : address);
      if (!url.hasAuthority) return null;
      return PaywallClip(url: url, captions: [
        for (final c in m['captions'] as List? ?? const [])
          (from: (c['from'] as num).toDouble(), to: (c['to'] as num).toDouble(), text: c['text'] as String),
      ]);
    } catch (_) {
      return null;
    }
  }
}

class Plans {
  const Plans({required this.provider, required this.plans, this.clip, this.sentUpiReceiver});
  final String provider; // none | fake | google | razorpay
  final List<Plan> plans;
  final PaywallClip? clip; // null: the hard paywall shows no video
  final String? sentUpiReceiver; // as the server sent it; what may be shown is [upiReceiver]

  /// The name UPI apps show as the receiver. Null when there is none, and always when Razorpay does not take the money.
  String? get upiReceiver {
    final name = sentUpiReceiver?.trim() ?? '';
    return provider == 'razorpay' && name.isNotEmpty ? name : null;
  }

  Plan? byId(String id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory Plans.fromJson(Map<String, dynamic> j, {String base = ''}) => Plans(
        provider: j['provider'] as String,
        plans: [for (final p in j['plans'] as List) Plan.fromJson(p as Map<String, dynamic>)],
        clip: PaywallClip.tryParse(j['paywall_video'], base),
        sentUpiReceiver: switch (j['upi_receiver']) { final String name => name, _ => null },
      );
}

/// The verified recurring amount Google Play returned for the active subscription.
class RenewalPrice {
  const RenewalPrice({required this.amountMicros, required this.currency});
  final int amountMicros;
  final String currency;

  static RenewalPrice? tryParse(Object? value) {
    if (value case {'amount_micros': final int amount, 'currency': final String currency}
        when amount > 0 && RegExp(r'^[A-Z]{3}$').hasMatch(currency)) {
      return RenewalPrice(amountMicros: amount, currency: currency);
    }
    return null;
  }
}

/// What the server says this person has. The server decides; the app only shows it.
class Subscription {
  const Subscription({required this.premium, this.plan, this.expiresAt, this.autoRenewing = false, this.trial = false, this.source, this.provider = 'none', this.renewalPrice});
  final bool premium;
  final String? plan;
  final DateTime? expiresAt;
  final bool autoRenewing; // false once cancelled: access runs to [expiresAt] and then ends
  final bool trial;
  final String? source; // who takes the money: google | razorpay
  final String provider;
  final RenewalPrice? renewalPrice;

  static const free = Subscription(premium: false);

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        premium: j['premium'] as bool,
        plan: j['plan'] as String?,
        expiresAt: j['expires_at'] == null ? null : DateTime.parse(j['expires_at'] as String).toLocal(),
        autoRenewing: j['auto_renewing'] as bool? ?? false,
        trial: j['trial'] as bool? ?? false,
        source: j['source'] as String?,
        provider: j['provider'] as String? ?? 'none',
        renewalPrice: RenewalPrice.tryParse(j['renewal_price']),
      );
}
