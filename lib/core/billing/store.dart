import '../api/billing.dart';

/// Where a purchase is made. Google Play will be one; until it is connected the fake store stands in. It hands back
/// the purchase token that the server then checks with the store.
abstract class Store {
  /// Starts a purchase of [plan]. Returns the purchase token, or null if the person backed out.
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm});
}

/// A test store. The server only accepts its tokens when it is itself in fake-store mode.
class FakeStore implements Store {
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) async {
    if (!await confirm()) return null;
    return 'fake:${plan.id}:${trial ? 'trial' : 'paid'}:${DateTime.now().microsecondsSinceEpoch}';
  }
}
