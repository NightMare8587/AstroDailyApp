import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/state/billing.dart';

import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/features/today/planet_story_page.dart' show planetCardSharer;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'google_paywall_test.dart' show FakeGoogleStore;

const me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);
Finder k(String key) => find.byKey(ValueKey(key));

const free = Subscription(premium: false, provider: 'fake');

Future<FakeApi> pump(WidgetTester tester, {FakeApi? api, Map<String, Object> prefs = const {}}) async {
  final a = api ?? FakeApi();
  a.profiles.add(me);
  await pumpApp(tester, api: a, prefs: prefs);
  return a;
}

/// The buy button shows a spinner that never stops while the store is open, so wait a moment instead of settling.
Future<void> tapBuy(WidgetTester tester) async {
  await tester.ensureVisible(k('buy'));
  await tester.pump();
  await tester.tap(k('buy'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> answerStore(WidgetTester tester, {required bool buy}) async {
  await tester.tap(k(buy ? 'test-store-yes' : 'test-store-no'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

Future<void> openPremiumFromMe(WidgetTester tester) async {
  await tester.tap(k('tab-4'));
  await tester.pumpAndSettle();
  await tapKey(tester, const ValueKey('me-premium'));
}

void main() {
  group('the Premium page', () {
    testWidgets('Me offers it, and it shows the features as a short grid and the two plans', (tester) async {
      await pump(tester, api: FakeApi()..sub = free);
      await tester.tap(k('tab-4'));
      await tester.pumpAndSettle();
      expect(find.text('See what Premium adds'), findsOneWidget);
      await tapKey(tester, const ValueKey('me-premium'));
      expect(k('paywall-title'), findsOneWidget);
      expect(k('paywall-title'), findsOneWidget);
      expect(k('plan-free'), findsOneWidget);
      expect(k('plan-monthly'), findsOneWidget);
      expect(k('plan-yearly'), findsOneWidget);
      expect(k('compare-table'), findsOneWidget);
      final h = [for (final id in ['plan-free', 'plan-monthly', 'plan-yearly']) tester.getSize(k(id)).height];
      expect(h[1], h[2]); // the badge card is as tall as the others
      expect(h[0], h[2]);
      expect(k('plan-toggle'), findsNothing); // three cards, no switch
      expect(find.text('Save 32%'), findsOneWidget);
      expect(find.text('Continue with Yearly · ₹399'), findsOneWidget); // yearly is chosen at first
      expect(find.textContaining('trial'), findsNothing); // a direct payment: no trial wording
      expect(find.textContaining('days free'), findsNothing);
      expect(find.text('Renews automatically.'), findsOneWidget);
      expect(find.text('Cancel anytime in Google Play.'), findsOneWidget);
      expect(find.text('3 free a day', skipOffstage: false), findsOneWidget);
      expect(find.text('30 a day', skipOffstage: false), findsOneWidget);
    });

    testWidgets('the comparison table shows the new free limits for accounts with them', (tester) async {
      await pump(
        tester,
        api: FakeApi()..sub = free,
        prefs: {'dhruv_reply_reset:u1:kind': 'first_day'},
      );
      await openPremiumFromMe(tester);
      expect(find.text('3 first day, then 1 a day', skipOffstage: false), findsOneWidget);
      expect(find.text('3 free a day', skipOffstage: false), findsNothing);
    });

    testWidgets('the comparison table in Hindi shows the new free limits too', (tester) async {
      await pump(
        tester,
        api: FakeApi()..sub = free,
        prefs: {'lang': 'hi', 'dhruv_reply_reset:u1:kind': 'daily'},
      );
      await openPremiumFromMe(tester);
      expect(find.text('पहले दिन 3, फिर रोज़ 1', skipOffstage: false), findsOneWidget);
      expect(find.text('रोज़ 3 मुफ़्त', skipOffstage: false), findsNothing);
    });

    for (final (label, sub, line) in [
      ('trial without a price', Subscription(premium: true, plan: 'monthly', trial: true, autoRenewing: true, provider: 'google', source: 'google', expiresAt: DateTime(2027, 1, 4)), 'Your plan starts on 4 Jan 2027'),
      ('trial with a known price', Subscription(premium: true, plan: 'monthly', trial: true, autoRenewing: true, provider: 'google', source: 'google', expiresAt: DateTime(2027, 1, 4), renewalPrice: RenewalPrice(amountMicros: 299000000, currency: 'INR')), '₹299 a month from 4 Jan 2027'),
      ('stopped renewal', Subscription(premium: true, plan: 'monthly', autoRenewing: false, provider: 'google', source: 'google', expiresAt: DateTime(2027, 1, 4)), 'Premium until 4 Jan 2027'),
      ('old Razorpay trial', Subscription(premium: true, plan: 'monthly', trial: true, autoRenewing: true, provider: 'razorpay', source: 'razorpay', expiresAt: DateTime(2027, 1, 4)), 'Trial. First auto-pay on 4 Jan 2027'),
    ]) {
      testWidgets('the Me card never shows a bare date: $label', (tester) async {
        await pump(tester, api: FakeApi()..sub = sub);
        await tester.tap(k('tab-4'));
        await tester.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
      });
    }

    testWidgets('buying the yearly plan (the one chosen at first) goes through the test store and unlocks', (tester) async {
      final api = await pump(tester, api: FakeApi()..sub = free);
      await openPremiumFromMe(tester);
      await tapBuy(tester);
      expect(k('test-store'), findsOneWidget);
      expect(find.textContaining('Buy Yearly for ₹399'), findsOneWidget);
      await answerStore(tester, buy: true);
      expect(api.bought.single, startsWith('fake:yearly:paid:'));
      expect(k('premium-status'), findsOneWidget);
      expect(find.text('You have Premium'), findsOneWidget);
      expect(find.textContaining('Renews on'), findsOneWidget);
      expect(analyticsLog.events, containsAllInOrder([
        'paywall_view {source: me}',
        'purchase_started {plan: yearly, source: me}',
        'purchase {plan: yearly, source: me, value: 399.0, currency: INR}',
      ]));
      expect(analyticsLog.props['premium'], 'true');
      await tapKey(tester, const ValueKey('paywall-close'));
      expect(analyticsLog.events, isNot(contains('paywall_closed {source: me}')));
    });

    testWidgets('the close button leaves the page', (tester) async {
      await pump(tester, api: FakeApi()..sub = free);
      await openPremiumFromMe(tester);
      expect(k('paywall-title'), findsOneWidget);
      await tapKey(tester, const ValueKey('paywall-close'));
      expect(k('buy'), findsNothing);
      expect(k('me-premium'), findsOneWidget);
      expect(analyticsLog.events.where((e) => e == 'paywall_closed {source: me}'), hasLength(1));
    });

    testWidgets('each opening reports a view and a failed report leaves the paywall usable', (tester) async {
      final api = await pump(tester, api: FakeApi()..sub = free..paywallSeenFails = true);
      expect(api.paywallViews, 0);
      await openPremiumFromMe(tester);
      expect(api.paywallViews, 1);
      expect(k('buy'), findsOneWidget);
      await tapKey(tester, const ValueKey('paywall-close'));
      await tapKey(tester, const ValueKey('me-premium'));
      expect(api.paywallViews, 2);
    });

    testWidgets('choosing monthly buys monthly; backing out of the test store buys nothing', (tester) async {
      final api = await pump(tester, api: FakeApi()..sub = free);
      await openPremiumFromMe(tester);
      await tapKey(tester, const ValueKey('plan-monthly'));
      expect(find.text('Continue with Monthly · ₹49'), findsOneWidget);
      await tapBuy(tester);
      await answerStore(tester, buy: false);
      expect(api.bought, isEmpty);
      expect(k('premium-status'), findsNothing);
      expect(analyticsLog.events, containsAllInOrder([
        'plan_selected {plan: monthly, source: me}',
        'purchase_started {plan: monthly, source: me}',
        'purchase_cancelled {plan: monthly, source: me}',
      ]));
      expect(analyticsLog.events.where((e) => e.startsWith('purchase_failed')), isEmpty);
      await tapBuy(tester);
      await answerStore(tester, buy: true);
      expect(api.bought.single, startsWith('fake:monthly:paid:'));
      expect(find.text('Premium is now active.'), findsOneWidget);
    });

    testWidgets('a purchase the server refuses says so and stays free', (tester) async {
      final api = FakeApi()..sub = free;
      await pump(tester, api: api);
      await openPremiumFromMe(tester);
      api.buyFails = true;
      await tapBuy(tester);
      await answerStore(tester, buy: true);
      expect(k('purchase-failed'), findsOneWidget);
      expect(k('premium-status'), findsNothing);
      expect(analyticsLog.events, contains('purchase_failed {plan: yearly, source: me}'));
      expect(analyticsLog.events.where((e) => e.startsWith('purchase_cancelled')), isEmpty);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(analyticsLog.events, contains('paywall_closed {source: me}'));
    });

    testWidgets('with no store connected the button is off and says subscriptions are not available yet', (tester) async {
      final api = FakeApi()
        ..sub = const Subscription(premium: false, provider: 'none')
        ..plansResult = const Plans(provider: 'none', plans: [Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7)]);
      await pump(tester, api: api);
      await openPremiumFromMe(tester);
      expect(tester.widget<InkWell>(k('buy')).onTap, isNull);
      expect(find.text('Subscriptions are not available yet.'), findsOneWidget);
    });

    testWidgets('a paying account sees when it renews, can cancel (test) and then sees when it ends', (tester) async {
      final api = FakeApi()..sub = Subscription(premium: true, plan: 'monthly', expiresAt: DateTime.now().add(const Duration(days: 20)), autoRenewing: true, provider: 'fake');
      await pump(tester, api: api);
      await openPremiumFromMe(tester);
      expect(find.textContaining('Renews on'), findsOneWidget);
      await tapKey(tester, const ValueKey('test-cancel'));
      expect(find.textContaining('Ends on'), findsOneWidget);
      expect(k('test-cancel'), findsNothing);
      await tapKey(tester, const ValueKey('test-end'));
      expect(k('premium-status'), findsNothing); // back to the plans
      expect(k('buy'), findsOneWidget);
      expect(find.textContaining('Continue with Yearly'), findsOneWidget); // and on Yearly again
    });

    testWidgets('in Hindi the page and the plans are in Hindi', (tester) async {
      await pump(tester, api: FakeApi()..sub = free, prefs: {'lang': 'hi'});
      await openPremiumFromMe(tester);
      expect(k('paywall-title'), findsOneWidget);
      expect(find.text('वार्षिक'), findsOneWidget);
      expect(k('plan-free'), findsOneWidget);
      expect(find.text('वार्षिक के साथ आगे बढ़ें · ₹399'), findsOneWidget);
      expect(
        find.text('अपने आप नवीनीकृत होता है।'),
        findsOneWidget,
      );
      expect(
        find.text('Google Play में कभी भी रद्द करें।'),
        findsOneWidget,
      );
      expect(find.text('रोज़ 3 मुफ़्त', skipOffstage: false), findsOneWidget);
      expect(find.text('रोज़ 30', skipOffstage: false), findsOneWidget);
    });
  });

  group('what a free account sees locked', () {
    testWidgets('Today: a free account sees a lock where the best time is, and it opens Premium', (tester) async {
      await pump(tester, api: FakeApi()..sub = free..windowsLocked = true);
      expect(k('best-time-card'), findsNothing);
      expect(k('best-time-locked'), findsOneWidget);
      await tapKey(tester, const ValueKey('best-time-locked'));
      expect(k('paywall-title'), findsOneWidget);
      expect(analyticsLog.events, containsAllInOrder([
        'lock_tap {feature: best_time}',
        'paywall_view {source: best_time}',
      ]));
    });

    testWidgets('Today: a later day on the strip stays on Today; a free account sees a lock there and it opens Premium', (tester) async {
      await pump(tester, api: FakeApi()..sub = free);
      expect(find.byIcon(Icons.lock_outline_rounded), findsWidgets); // the later tiles carry a small lock
      await tapKey(tester, const ValueKey('day-tile-3'));
      expect(k('locked-day'), findsOneWidget);
      expect(k('open-calendar'), findsOneWidget); // still on Today: no Calendar page was opened
      expect(k('best-time-card'), findsNothing);
      await tapKey(tester, const ValueKey('locked-day-open'));
      expect(k('paywall-title'), findsOneWidget);
    });

    testWidgets('Today: a paying account sees that day in place, without the written paragraph', (tester) async {
      await pump(tester);
      await tapKey(tester, const ValueKey('day-tile-3'));
      expect(k('locked-day'), findsNothing);
      expect(k('best-time-card'), findsOneWidget);
      expect(k('daily-text'), findsNothing); // the written paragraph is for today and tomorrow only
      await tapKey(tester, const ValueKey('day-tile-0'));
      expect(k('daily-text'), findsOneWidget);
    });

    testWidgets('Today: a paying account sees the best time', (tester) async {
      await pump(tester);
      expect(k('best-time-card'), findsOneWidget);
      expect(k('best-time-locked'), findsNothing);
    });

    testWidgets('Today: a free account sees Career and Money open and Love, Health and Mind locked', (tester) async {
      await pump(tester, api: FakeApi()..sub = free);
      for (final key in ['career', 'money']) {
        expect(find.descendant(of: k('area-tile-$key'), matching: find.byIcon(Icons.lock_outline_rounded)), findsNothing, reason: key);
      }
      for (final key in ['relationships', 'health', 'mind']) {
        expect(find.descendant(of: k('area-tile-$key'), matching: find.byIcon(Icons.lock_outline_rounded)), findsOneWidget, reason: key);
      }
      await tapKey(tester, const ValueKey('area-tile-mind'));
      expect(k('paywall-title'), findsOneWidget);
    });

    testWidgets('Today: a paying account has no area locked', (tester) async {
      await pump(tester);
      expect(find.descendant(of: k('area-tile-mind'), matching: find.byIcon(Icons.lock_outline_rounded)), findsNothing);
    });

    testWidgets('Today: a free account reads the opening of the horoscope, then a blurred lock that opens Premium', (tester) async {
      final api = FakeApi()..sub = free..dailyTextLocked = true;
      await pump(tester, api: api);
      expect(find.text('${api.dailyText.split('.').first}.'), findsOneWidget);
      expect(k('daily-text-premium'), findsOneWidget);
      expect(find.text('Read the rest of today'), findsOneWidget);
      await tester.ensureVisible(k('daily-text-premium'));
      await tester.pump();
      await tapKey(tester, const ValueKey('daily-text-premium'));
      expect(k('paywall-title'), findsOneWidget);
    });

    testWidgets('Today: a paying account reads the whole horoscope and sees no lock', (tester) async {
      final api = FakeApi();
      await pump(tester, api: api);
      expect(find.text(api.dailyText), findsOneWidget);
      expect(k('daily-text-premium'), findsNothing);
    });

    testWidgets('Planets: the free card shares normally and one hint opens Premium', (tester) async {
      await pump(tester, api: FakeApi()..sub = free..planetsLocked = true);
      await tapKey(tester, const ValueKey('planets-entry'));
      expect(k('planet-card-relationships'), findsOneWidget);
      expect(k('planet-dot-0'), findsOneWidget);
      expect(k('planet-headline'), findsOneWidget);
      expect(k('planet-share'), findsOneWidget);
      expect(k('planet-lock'), findsNothing);
      expect(find.text('See all 5 planets today'), findsOneWidget);
      await tapKey(tester, const ValueKey('planet-unlock'));
      expect(k('paywall-title'), findsOneWidget);
    });

    testWidgets('Planets: sharing hands the card over as a picture with the app name on it', (tester) async {
      final shared = <(Uint8List, String)>[];
      final old = planetCardSharer;
      planetCardSharer = (png, name) async => shared.add((png, name));
      addTearDown(() => planetCardSharer = old);
      await pump(tester);
      await tapKey(tester, const ValueKey('planets-entry'));
      expect(k('planet-watermark'), findsNothing); // the name is drawn only for the picture
      await tester.runAsync(() async {
        await tester.tap(k('planet-share'));
        await tester.pump();
        // Rendering the picture takes real time, and more of it when the whole suite is running.
        for (var i = 0; i < 100 && shared.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          await tester.pump();
        }
      });
      await tester.pump();
      expect(shared, hasLength(1));
      expect(shared.single.$2, 'astrodaily-career.png');
      expect(shared.single.$1.take(4).toList(), [0x89, 0x50, 0x4E, 0x47]); // a PNG
      expect(k('planet-watermark'), findsNothing); // and gone again afterwards
    });

    testWidgets('Calendar: days after tomorrow are dimmed with one line to Premium, and their card opens Premium', (tester) async {
      final api = FakeApi()..sub = free..lockedAfterDay = 12;
      await pump(tester, api: api);
      tester.view.physicalSize = const Size(1080, 4800); // tall enough that the whole month is built
      addTearDown(tester.view.resetPhysicalSize);
      await tester.tap(k('open-calendar'));
      await tester.pumpAndSettle();
      expect(k('cal-unlock'), findsOneWidget); // one pinned button, not a lock on every day
      expect(find.text('Unlock every day’s score'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsNothing);
      await tester.tap(k('cal-day-13'));
      await tester.pumpAndSettle();
      expect(find.text('Unlock this day'), findsOneWidget);
      await tester.tap(k('cal-open-day'));
      await tester.pumpAndSettle();
      expect(k('paywall-title'), findsOneWidget);
    });

    testWidgets('Ask: when the free messages run out there is a way to Premium', (tester) async {
      final api = FakeApi()
        ..sub = free
        ..plansResult = const Plans(provider: 'google', plans: [
          Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 0),
        ]);
      await pumpApp(tester, api: api, prefs: {'rashi': 4},
        overrides: [storeProvider('google').overrideWithValue(FakeGoogleStore())]);
      await tester.tap(k('tab-2'));
      await tester.pumpAndSettle();
      api.chatSendStatus = 429;
      api.chatSendReason = 'daily_limit';
      await tester.enterText(k('ask-input'), 'Hello guide');
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(find.text("Let's continue a bit later"), findsOneWidget);
      expect(k('dhruv-premium-card'), findsOneWidget);
      expect(k('ask-input'), findsNothing);
      expect(k('ask-send'), findsNothing);
      await tapKey(tester, const ValueKey('ask-premium'));
      expect(k('paywall-title'), findsOneWidget);
      expect(analyticsLog.events, containsAllInOrder([
        'ask_limit_reached {source: app}',
        'paywall_view {source: ask_limit}',
      ]));
      await tapBuy(tester);
      expect(k('ask-input'), findsOneWidget);
    });

    testWidgets('Ask: a paying account that hits the limit gets no upsell', (tester) async {
      final api = FakeApi();
      await pump(tester, api: api);
      await tester.tap(k('tab-2'));
      await tester.pumpAndSettle();
      api.chatSendStatus = 429;
      api.chatSendReason = 'daily_limit';
      await tester.enterText(k('ask-input'), 'Hello guide');
      await tapKey(tester, const ValueKey('ask-send'));
      await tester.pumpAndSettle();
      expect(k('ask-problem'), findsOneWidget);
      expect(k('ask-premium'), findsNothing);
    });
  });
}
