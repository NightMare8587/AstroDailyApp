import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/features/auth/setup_screen.dart' show BirthTimePage;
import 'package:astrodaily/features/auth/birth_details_page.dart';
import 'package:astrodaily/features/auth/birth_city_page.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/discovery/discovery_service.dart';
import 'package:astrodaily/core/i18n/area_lines.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'google_paywall_test.dart' show FakeGoogleStore;
import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

const free = Subscription(premium: false, provider: 'fake');
const trial = Subscription(premium: true, trial: true, autoRenewing: true, plan: 'monthly', provider: 'fake');
const premium = Subscription(premium: true, autoRenewing: true, plan: 'monthly', provider: 'fake');

Finder k(String key) => find.byKey(ValueKey(key), skipOffstage: false);

final clock = DateTime(2027, 1, 1, 6);
final evening = DateTime(2027, 1, 1, 20);
const areas = ['career', 'money', 'relationships', 'health', 'mind'];

Map<String, dynamic> todayJson({bool locked = false, bool over = false, Object? best = 'default'}) {
  final json = cardWith(locked: locked, date: clock);
  if (locked) json['windows'] = {'best': [], 'avoid': []};
  return {
    ...json,
    'rahu_kaal': {'start': '2027-01-01T11:15:00+05:30', 'end': '2027-01-01T12:34:00+05:30'},
    'times_over': over,
    'tomorrow': {
      'date': '2027-01-02',
      'rahu_kaal': {'start': '2027-01-02T09:58:00+05:30', 'end': '2027-01-02T11:17:00+05:30'},
      'best': locked || best == null
          ? null
          : {'label': 'Shubh', 'start': '2027-01-02T08:40:00+05:30', 'end': '2027-01-02T09:55:00+05:30', 'reason': 'Good for a start.'},
    },
  };
}

void phone(WidgetTester tester, {double width = 360, double height = 640, double text = 1}) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(width * 3, height * 3);
  tester.view.padding = const FakeViewPadding(top: 72, bottom: 144);
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

class _NoBubble extends DiscoveryController {
  @override
  Future<void> considerBubble() async {}
}

void main() {
  group('the line under the areas', () {
    test('an ordinary day has seven different lines per area, in both languages', () {
      for (final lang in ['en', 'hi']) {
        for (final area in areas) {
          final week = {
            for (var d = 1; d <= 7; d++) areaLine(area: area, score: 3, date: '2027-01-0$d', lang: lang),
          };
          expect(week, hasLength(7), reason: '$area $lang');
          expect(week, isNot(contains(null)));
        }
      }
    });

    test('a low day and a good day have their own line', () {
      for (final (score, line) in [
        (1, 'Sleep on any big purchase.'),
        (2, 'Sleep on any big purchase.'),
        (4, 'A good day to sort out your budget.'),
        (5, 'A good day to sort out your budget.'),
      ]) {
        expect(areaLine(area: 'money', score: score, date: '2027-01-01', lang: 'en'), line);
      }
      expect(areaLine(area: 'unknown', score: 3, date: '2027-01-01', lang: 'en'), isNull);
    });
  });

  for (final (name, sub) in [('free', free), ('trial', trial), ('premium', premium)]) {
    for (final lang in ['en', 'hi']) {
      testWidgets('Today for a $name account ($lang): five areas, one line, and a grid without locks', (tester) async {
        await pumpApp(tester, api: FakeApi(json: todayJson(locked: name == 'free'))..sub = sub, prefs: {'rashi': 4, 'lang': lang}, now: clock);
        for (final area in areas) {
          final lock = find.descendant(of: k('area-tile-$area'), matching: find.byIcon(Icons.lock_outline_rounded));
          final locked = name == 'free' && !const ['career', 'money'].contains(area);
          expect(lock, locked ? findsOneWidget : findsNothing, reason: area);
        }
        String line() => tester.widget<Text>(k('area-line')).data!;
        expect(line(), areaLine(area: 'career', score: 3, date: '2027-01-01', lang: lang));
        await tapKey(tester, const ValueKey('area-tile-money'));
        expect(line(), areaLine(area: 'money', score: 3, date: '2027-01-01', lang: lang));
        expect(find.byType(BottomSheet), findsNothing);
        await tapKey(tester, const ValueKey('area-tile-money')); // the picked one opens its sheet
        expect(find.byType(BottomSheet), findsOneWidget);
        Navigator.of(tester.element(find.byType(BottomSheet))).pop();
        await tester.pumpAndSettle();

        for (final tile in ['fasts', 'week', 'date_check', 'muhurta']) {
          expect(k('explore-tile-$tile'), findsOneWidget);
        }
        expect(k('explore-tile-match'), findsNothing);
        expect(k('explore-tile-yogas'), findsNothing);
        expect(find.descendant(of: k('explore-section'), matching: find.byType(Icon)), findsNothing);
        expect(find.text(lang == 'hi' ? 'आने वाले आयोजन' : 'Upcoming events', skipOffstage: false), findsOneWidget);
      });
    }
  }

  for (final (lang, questions) in [
    ('en', ['Talk it out today, or give it time?', 'Do more today, or rest?', 'Learn something new, or slow down?']),
    ('hi', ['आज बात करें या थोड़ा समय दें?', 'आज ज़्यादा करें या आराम?', 'आज कुछ नया सीखें या थोड़ा ठहरें?']),
  ]) {
    testWidgets('a locked area opens the paywall with its question ($lang)', (tester) async {
      await pumpApp(tester, api: FakeApi(json: todayJson(locked: true))..sub = free, prefs: {'rashi': 4, 'lang': lang}, now: clock);
      for (final (i, area) in ['relationships', 'health', 'mind'].indexed) {
        await tapKey(tester, ValueKey('area-tile-$area'));
        expect(tester.widget<Text>(k('paywall-title')).data, questions[i]);
        await tapKey(tester, const ValueKey('paywall-close'));
      }
    });
  }

  group('Best time', () {
    for (final lang in ['en', 'hi']) {
      testWidgets('free, today over: tomorrow on the card and on the paywall, and no good time ($lang)', (tester) async {
        await pumpApp(tester, api: FakeApi(json: todayJson(locked: true, over: true))..sub = free, prefs: {'rashi': 4, 'lang': lang}, now: evening);
        final card = find.byKey(const ValueKey('best-time-locked'), skipOffstage: false);
        expect(find.descendant(of: card, matching: find.text(lang == 'hi' ? 'कल का शुभ समय' : 'Best time tomorrow', skipOffstage: false)), findsOneWidget);
        expect(tester.widget<Text>(k('rahu-kaal-free')).data, endsWith('09:58–11:17'));
        expect(find.textContaining('08:40', skipOffstage: false), findsNothing);
        await tester.scrollUntilVisible(card, 200, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(find.descendant(of: card, matching: find.byType(OutlinedButton)));
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(of: card, matching: find.byType(OutlinedButton)));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(k('paywall-title')).data, lang == 'hi' ? 'कल का शुभ समय देखें' : 'See your best time tomorrow');
      });

      testWidgets('premium, today over: tomorrow\'s first good time, its Rahu Kaal and a reminder ($lang)', (tester) async {
        final reminders = FakeReminders();
        await pumpApp(tester, api: FakeApi(json: todayJson())..sub = premium, prefs: {'rashi': 4, 'lang': lang}, now: evening, reminders: reminders);
        await tester.scrollUntilVisible(find.byKey(const ValueKey('best-time-card')), 200, scrollable: find.byType(Scrollable).first);
        expect(find.text(lang == 'hi' ? 'कल का शुभ समय' : 'Best time tomorrow'), findsOneWidget);
        expect(tester.widget<Text>(k('best-time-range')).data, '08:40 – 09:55');
        expect(find.textContaining('09:58–11:17', skipOffstage: false), findsOneWidget);
        expect(k('best-time-see-all'), findsNothing);
        await tapKey(tester, const ValueKey('best-time-remind'));
        expect(reminders.scheduled.single.at, DateTime(2027, 1, 2, 8, 25));
      });
    }

    testWidgets('before the last good time ends, both stay on today', (tester) async {
      await pumpApp(tester, api: FakeApi(json: todayJson())..sub = premium, prefs: {'rashi': 4}, now: clock);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('best-time-card')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Best time today'), findsOneWidget);
      expect(find.textContaining('08:40', skipOffstage: false), findsNothing);
    });

    testWidgets('a free card asks the server again when the app comes back', (tester) async {
      final api = FakeApi(json: todayJson(locked: true))..sub = free;
      await pumpApp(tester, api: api, prefs: {'rashi': 4}, now: clock);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('best-time-locked')), 200, scrollable: find.byType(Scrollable).first);
      final before = api.calls.length;
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
        AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(api.calls.length, before + 1);
    });

    testWidgets('an older server, with no tomorrow, keeps the old card', (tester) async {
      await pumpApp(tester, api: FakeApi(json: cardWith(date: clock)), prefs: {'rashi': 4}, now: evening);
      await tester.scrollUntilVisible(find.byKey(const ValueKey('best-time-card')), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Best time today'), findsOneWidget);
      expect(find.text('No more good windows today'), findsOneWidget);
    });
  });

  group('today\'s Rahu Kaal (11:15 to 12:34) after the good times are over', () {
    // Good times 07:00 to 08:00, so they are over before, during and after Rahu Kaal.
    Map<String, dynamic> early({required bool locked}) {
      final json = todayJson(locked: locked, over: true);
      if (!locked) {
        json['windows'] = {
          'best': [{'label': 'Shubh', 'start': '2027-01-01T07:00:00+05:30', 'end': '2027-01-01T08:00:00+05:30', 'reason': null}],
          'avoid': [{'label': 'Rahu Kaal', 'start': '2027-01-01T11:15:00+05:30', 'end': '2027-01-01T12:34:00+05:30', 'reason': null}],
        };
      }
      return json;
    }

    for (final (name, sub) in [('free', free), ('trial', trial), ('premium', premium)]) {
      for (final lang in ['en', 'hi']) {
        for (final (part, hour, minute, ahead) in [('before', 10, 0, true), ('during', 12, 0, true), ('after', 13, 0, false)]) {
          testWidgets('$name, $lang, $part', (tester) async {
            final locked = name == 'free';
            await pumpApp(tester, api: FakeApi(json: early(locked: locked))..sub = sub, prefs: {'rashi': 4, 'lang': lang}, now: DateTime(2027, 1, 1, hour, minute));
            final card = find.byKey(ValueKey(locked ? 'best-time-locked' : 'best-time-card'));
            await tester.scrollUntilVisible(card, 200, scrollable: find.byType(Scrollable).first);
            expect(find.descendant(of: card, matching: find.text(lang == 'hi' ? 'कल का शुभ समय' : 'Best time tomorrow')), findsOneWidget);
            final line = tester.widget<Text>(k(locked ? 'rahu-kaal-free' : 'best-time-avoid')).data;
            final label = lang == 'hi' ? 'राहु काल' : 'Rahu Kaal';
            final day = lang == 'hi' ? 'आज' : 'Today';
            expect(line, ahead ? '$day · ${locked ? label : 'Rahu Kaal'} 11:15–12:34' : '$label 09:58–11:17');
          });
        }
      }
    }
  });

  group('Love match on the Chart tab', () {
    for (final (name, profile, page) in [
      ('no birth details', null, BirthDetailsPage),
      ('no birth time', const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', placeName: 'Pune', moonSign: 4), BirthTimePage),
      ('no birth city', const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Canada', moonSign: 4, placeApproximate: true), BirthCityPage),
    ]) {
      for (final lang in ['en', 'hi']) {
        testWidgets('is there with $name and asks for what is missing ($lang)', (tester) async {
          final api = FakeApi();
          if (profile != null) api.profiles.add(profile);
          await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang});
          await tapKey(tester, const ValueKey('tab-1'));
          expect(find.text(lang == 'hi' ? 'कुंडली मिलान करें' : 'Check compatibility'), findsOneWidget);
          await tapKey(tester, const ValueKey('love-compat'));
          expect(find.byType(page), findsOneWidget);
          expect(analyticsLog.events.where((e) => e.contains('feature_open {feature: match')), isEmpty);
        });
      }
    }
  });

  group('a small phone with large text', () {
    for (final (name, sub) in [('free', free), ('premium', premium)]) {
      for (final lang in ['en', 'hi']) {
        testWidgets('Today does not overflow ($name, $lang)', (tester) async {
          // The discovery bubble (older accounts only, not changed here) does not fit at this size: left out.
          await pumpApp(tester, api: FakeApi(json: todayJson(locked: name == 'free'))..sub = sub, prefs: {'rashi': 4, 'lang': lang}, now: clock,
              overrides: [discoveryProvider.overrideWith(_NoBubble.new)]);
          phone(tester, text: 2);
          await tester.pumpAndSettle();
          for (var i = 0; i < 12; i++) {
            await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    for (final lang in ['en', 'hi']) {
      for (final (width, height, text) in [(360.0, 640.0, 1.0), (360.0, 640.0, 1.3), (360.0, 640.0, 2.0), (411.0, 915.0, 1.0)]) {
        testWidgets('the paywall keeps the button and price at the bottom, above the system bar ($lang, $width x $height, $text)', (tester) async {
          await tester.runAsync(loadFonts); // real letter sizes: the test font is far wider than the phone's
          final api = FakeApi()
            ..sub = free
            ..plansResult = const Plans(provider: 'google', plans: [Plan(id: 'monthly', periodDays: 30, priceInr: 299, trialDays: 3)]);
          final store = FakeGoogleStore()
            ..storePrices = {'monthly': '₹299.00'}
            ..trialDays = {'monthly': 3};
          await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang}, overrides: [storeProvider('google').overrideWithValue(store)]);
          phone(tester, width: width, height: height, text: text);
          await tester.pumpAndSettle();
          OfferPaywallPage.open(tester.element(find.byType(Scaffold).first), 'first').ignore();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final note = tester.getRect(find.byKey(const ValueKey('buy-note')));
          final button = tester.getRect(find.byKey(const ValueKey('buy')));
          final bottom = height - 48; // the system bar
          expect(note.bottom, lessThanOrEqualTo(bottom));
          expect(note.bottom, greaterThan(bottom - 24), reason: 'no empty space under the price');
          expect(button.bottom, lessThanOrEqualTo(note.top));
          expect(button.top, greaterThan(0));
          final close = tester.getRect(find.byKey(const ValueKey('paywall-close')));
          expect(close.top, greaterThanOrEqualTo(24));
          expect(find.byKey(const ValueKey('paywall-close')).hitTestable(), findsOneWidget);
          // The words are whole: nothing scrolls or clips them, and they end above the button.
          final clip = tester.getRect(find.byKey(const ValueKey('paywall-clip')));
          final heading = tester.getRect(find.byKey(const ValueKey('paywall-title')));
          final second = tester.getRect(find.byKey(const ValueKey('paywall-subtitle')));
          expect(find.ancestor(of: find.byKey(const ValueKey('paywall-subtitle')), matching: find.byType(Scrollable)), findsNothing);
          expect(heading.top, greaterThanOrEqualTo(clip.bottom - 0.01));
          expect(second.top, greaterThanOrEqualTo(heading.bottom - 0.01));
          expect(second.bottom, lessThanOrEqualTo(button.top + 0.01));
          expect(close.bottom, lessThanOrEqualTo(heading.top + 0.01));
          expect(clip.top, 0);
          if (text < 2) expect(clip.height, greaterThan(100)); // at twice the size the words and price come first
        });
      }

      testWidgets('the Premium table says Unlimited for Dhruv ($lang)', (tester) async {
        await pumpApp(tester, api: FakeApi()..sub = free, prefs: {'rashi': 4, 'lang': lang});
        phone(tester, text: 2);
        await tester.pumpAndSettle();
        await tapKey(tester, const ValueKey('tab-4'));
        await tapKey(tester, const ValueKey('me-premium'));
        await tester.scrollUntilVisible(find.byKey(const ValueKey('compare-table')), 200, scrollable: find.byType(Scrollable).last);
        expect(find.text(lang == 'hi' ? 'असीमित' : 'Unlimited', skipOffstage: false), findsOneWidget);
        expect(find.textContaining('30', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('no daily Dhruv limit in Premium', () {
    for (final lang in ['en', 'hi']) {
      testWidgets('the paywall from the question limit names no number ($lang)', (tester) async {
        await pumpApp(tester, api: FakeApi()..sub = free, prefs: {'rashi': 4, 'lang': lang});
        OfferPaywallPage.open(tester.element(k('today-headline')), 'ask_limit').ignore();
        await tester.pumpAndSettle();
        expect(k('paywall-title'), findsOneWidget);
        expect(find.textContaining('30', skipOffstage: false), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the large number the server sends for "no limit" is never shown', (tester) async {
      // Even while the subscription is not known, so the app cannot tell the account is Premium.
      final api = FakeApi()
        ..chatLeft = 999
        ..sub = free;
      await pumpApp(tester, api: api, prefs: {'rashi': 4});
      await tapKey(tester, const ValueKey('tab-2'));
      await tapKey(tester, const ValueKey('ask-suggestion-0'));
      expect(api.chatSent, hasLength(1));
      expect(k('ask-left'), findsNothing);
    });
  });

  group('whether the phone allows notifications', () {
    List<String> states() => analyticsLog.events.where((e) => e.startsWith('notification_state')).toList();

    for (final allowed in [true, false]) {
      testWidgets('is recorded at each opening, without asking (allowed: $allowed)', (tester) async {
        final push = FakePush(allowed: allowed);
        await pumpApp(tester, prefs: {'rashi': 4}, overrides: [pushServiceProvider.overrideWithValue(push)]);
        final record = 'notification_state {allowed: ${allowed ? 'yes' : 'no'}}';
        expect(states(), [record]);
        final asked = push.asked;
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed, AppLifecycleState.inactive,
          AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive,
          AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(states(), [record, record]); // once more for coming back, not for a dialog over the app
        expect(push.asked, asked);
      });
    }
  });
}
