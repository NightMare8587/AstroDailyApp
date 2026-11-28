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

class Plans {
  const Plans({required this.provider, required this.plans});
  final String provider; // none | fake | google
  final List<Plan> plans;

  Plan? byId(String id) {
    for (final p in plans) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory Plans.fromJson(Map<String, dynamic> j) =>
      Plans(provider: j['provider'] as String, plans: [for (final p in j['plans'] as List) Plan.fromJson(p as Map<String, dynamic>)]);
}

/// What the server says this person has. The server decides; the app only shows it.
class Subscription {
  const Subscription({required this.premium, this.plan, this.expiresAt, this.autoRenewing = false, this.trial = false, this.provider = 'none'});
  final bool premium;
  final String? plan;
  final DateTime? expiresAt;
  final bool autoRenewing; // false once cancelled: access runs to [expiresAt] and then ends
  final bool trial;
  final String provider;

  static const free = Subscription(premium: false);

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        premium: j['premium'] as bool,
        plan: j['plan'] as String?,
        expiresAt: j['expires_at'] == null ? null : DateTime.parse(j['expires_at'] as String).toLocal(),
        autoRenewing: j['auto_renewing'] as bool? ?? false,
        trial: j['trial'] as bool? ?? false,
        provider: j['provider'] as String? ?? 'none',
      );
}
