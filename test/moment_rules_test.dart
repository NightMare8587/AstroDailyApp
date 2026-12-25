import 'package:astrodaily/core/app_moments/moment_rules.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryMomentStorage implements MomentStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

void main() {
  late DateTime now;
  late MemoryMomentStorage storage;
  late MomentRules rules;

  setUp(() {
    now = DateTime(2026, 1, 1, 10);
    storage = MemoryMomentStorage();
    rules = MomentRules(() => now, storage);
  });

  Future<void> openOn(DateTime day, {int times = 1}) async {
    now = day;
    for (var i = 0; i < times; i++) {
      await rules.recordOpen();
    }
  }

  Future<void> makeReviewEligible() async {
    await openOn(DateTime(2026, 1, 1), times: 2); // first open + 2 opens
    await openOn(DateTime(2026, 1, 2));
    await openOn(DateTime(2026, 1, 3));
    await openOn(DateTime(2026, 1, 4)); // 3 days after first open, 4 distinct days, 5 opens
  }

  group('review rules', () {
    test('needs 3 days since first open, 3 different days and at least 5 opens', () async {
      await openOn(DateTime(2026, 1, 1), times: 3);
      await openOn(DateTime(2026, 1, 2));
      await openOn(DateTime(2026, 1, 3));
      now = DateTime(2026, 1, 4, 10);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isTrue);

      // Only 2 different days, even after 3 days and 5 opens.
      storage.value = null;
      now = DateTime(2026, 1, 1, 10);
      await openOn(DateTime(2026, 1, 1), times: 4);
      await openOn(DateTime(2026, 1, 2));
      now = DateTime(2026, 1, 4, 10);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);
      await openOn(DateTime(2026, 1, 4));
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isTrue);

      // Fewer than 5 opens.
      storage.value = null;
      now = DateTime(2026, 1, 1, 10);
      await openOn(DateTime(2026, 1, 1));
      await openOn(DateTime(2026, 1, 2));
      await openOn(DateTime(2026, 1, 3));
      now = DateTime(2026, 1, 4, 10);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);

      // Five opens on 3 days but only 2 days since first open.
      storage.value = null;
      now = DateTime(2026, 1, 1, 10);
      await openOn(DateTime(2026, 1, 1), times: 3);
      await openOn(DateTime(2026, 1, 2));
      await openOn(DateTime(2026, 1, 3));
      now = DateTime(2026, 1, 3, 22);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);
    });

    test('all good-moment triggers are eligible once the base rules pass', () async {
      for (final trigger in [ReviewTrigger.dayLiked, ReviewTrigger.japaDone, ReviewTrigger.solarReturn]) {
        storage.value = null;
        now = DateTime(2026, 1, 1, 10);
        final r = MomentRules(() => now, storage);
        await r.recordOpen();
        await r.recordOpen();
        now = DateTime(2026, 1, 2);
        await r.recordOpen();
        now = DateTime(2026, 1, 3);
        await r.recordOpen();
        now = DateTime(2026, 1, 4);
        await r.recordOpen();
        expect(await r.canAskReview(trigger: trigger, version: 'v1'), isTrue, reason: trigger.name);
      }
    });

    test('dhruv reply read only becomes a good moment on the 3rd read', () async {
      await makeReviewEligible();
      expect(await rules.canAskReview(trigger: ReviewTrigger.dhruvReplyRead, version: 'v1'), isFalse);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dhruvReplyRead, version: 'v1'), isFalse);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dhruvReplyRead, version: 'v1'), isTrue);
    });

    test('blocked contexts do not ask and do not consume the request', () async {
      await makeReviewEligible();
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1', blocked: true), isFalse);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isTrue);
    });

    test('at most once per 90 days and once per app version', () async {
      await makeReviewEligible();
      expect(await rules.canAskReview(trigger: ReviewTrigger.japaDone, version: 'v1'), isTrue);
      await rules.markReviewRequested(version: 'v1');
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);

      now = DateTime(2026, 2, 1, 10); // 28 days later, new version still inside 90-day cooldown
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v2'), isFalse);

      now = DateTime(2026, 4, 10, 10); // >90 days later, same version: never twice in one version
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v2'), isTrue);

      await rules.markReviewRequested(version: 'v2');
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v3'), isFalse);
    });

    test('a damaged saved state never crashes and starts fresh', () async {
      storage.value = 'not json';
      await rules.recordOpen();
      now = DateTime(2026, 1, 4, 10);
      expect(await rules.canAskReview(trigger: ReviewTrigger.dayLiked, version: 'v1'), isFalse);
    });
  });

  group('update rules', () {
    test('needs an available update 2+ days old and a permitted flow', () async {
      expect(await rules.decideUpdate(available: false, stalenessDays: 5, immediateAllowed: true, flexibleAllowed: true, priority: 0), UpdateOffer.none);
      expect(await rules.decideUpdate(available: true, stalenessDays: null, immediateAllowed: true, flexibleAllowed: true, priority: 0), UpdateOffer.none);
      expect(await rules.decideUpdate(available: true, stalenessDays: 1, immediateAllowed: true, flexibleAllowed: true, priority: 0), UpdateOffer.none);
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: true, flexibleAllowed: true, priority: 0), UpdateOffer.flexible);
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: true, flexibleAllowed: false, priority: 0), UpdateOffer.none);
    });

    test('immediate flow is only for Play update priority 5', () async {
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: true, flexibleAllowed: true, priority: 5), UpdateOffer.immediate);
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: true, flexibleAllowed: true, priority: 4), UpdateOffer.flexible);
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: false, flexibleAllowed: true, priority: 5), UpdateOffer.flexible);
    });

    test('at most one offer every 3 days', () async {
      expect(await rules.decideUpdate(available: true, stalenessDays: 2, immediateAllowed: false, flexibleAllowed: true, priority: 0), UpdateOffer.flexible);
      await rules.markUpdateOffered();
      expect(await rules.decideUpdate(available: true, stalenessDays: 3, immediateAllowed: false, flexibleAllowed: true, priority: 0), UpdateOffer.none);
      now = now.add(const Duration(days: 2, hours: 23));
      expect(await rules.decideUpdate(available: true, stalenessDays: 3, immediateAllowed: false, flexibleAllowed: true, priority: 0), UpdateOffer.none);
      now = now.add(const Duration(hours: 2));
      expect(await rules.decideUpdate(available: true, stalenessDays: 3, immediateAllowed: false, flexibleAllowed: true, priority: 0), UpdateOffer.flexible);
    });
  });
}
