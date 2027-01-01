import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/state/billing.dart';
import '../core/state/providers.dart';
import 'api.dart';
import 'words.dart';

/// Where the dummy app is in the person's first visit.
enum Stage { chooser, question, answer, reply, app }

/// PREVIEW ONLY. Who is trying the app and what they have "bought". Nothing leaves the phone.
class PreviewSession extends ChangeNotifier {
  PreviewSession({required this.lang, required this.trialAd, this.yearly = false, this.stage = Stage.chooser}) : api = PreviewApi(lang: lang);
  final String lang;
  final bool trialAd; // came from a trial ad: the same app, and the offer starts with 3 free days
  final bool yearly; // an organic user who is offered the yearly plan; each person sees one plan
  final PreviewApi api;
  Stage stage;
  String choice = 'job';
  String? question; // the follow-up tapped on the first answer

  String? plan; // null: free
  bool charged = false; // the trial is over and money was "taken"
  bool cancelled = false;
  bool get premium => plan != null;

  void go(Stage to) {
    stage = to;
    notifyListeners();
  }

  void buy() {
    plan = yearly ? 'yearly' : 'monthly';
    charged = !trialAd; // organic users have no trial: they pay today
    cancelled = false;
    _apply();
  }

  void setCancelled(bool value) {
    cancelled = value;
    _apply();
  }

  /// Jump past the end of the trial: charged, or (when cancelled) back to what a person who does not pay gets.
  void endTrial() {
    api.nextDay();
    if (cancelled) {
      plan = null;
      cancelled = false;
    } else {
      charged = true;
    }
    _apply();
  }

  DateTime get until => !trialAd ? (yearly ? yearlyRenews : subscribeRenews) : (charged ? secondCharge : chargeOn);

  void _apply() {
    api.setPremium(premium, plan: plan, until: until, trial: !charged, autoRenewing: !cancelled);
    notifyListeners();
  }
}

final previewSessionProvider = Provider<PreviewSession>((_) => throw UnimplementedError());

/// Everything that depends on having paid is asked again.
void refreshAccess(WidgetRef ref) {
  ref.invalidate(subscriptionProvider);
  ref.invalidate(cardProvider);
  ref.invalidate(dailyTextProvider);
  ref.invalidate(planetCardsProvider);
}
