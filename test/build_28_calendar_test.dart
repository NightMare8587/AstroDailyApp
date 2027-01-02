import 'dart:async';
import 'dart:io';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/calendar.dart';
import 'package:astrodaily/core/api/fasts.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/api/muhurta.dart';
import 'package:astrodaily/core/i18n/open_start_strings.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/features/calendar/date_check_page.dart';
import 'package:astrodaily/features/calendar/muhurta_page.dart';
import 'package:astrodaily/features/calendar/fasts_page.dart';
import 'package:astrodaily/features/calendar/week_page.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/features/premium/premium_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

final _lateEvening = DateTime.parse('2027-01-01T23:38:00+05:30');
final _today = DateTime(2027, 1, 1);

class _CalendarApi extends FakeApi {
  _CalendarApi({required bool premium, required bool trial}) {
    sub = Subscription(premium: premium, trial: trial, provider: 'fake');
    dateCheckFull = premium;
    if (!premium) lockedAfterDay = 2;
    upcomingFastDays = [
      FastDay(
        kind: 'ekadashi',
        date: DateTime(2027, 1, 3),
        paksha: 'krishna',
        name: const Named('Krishna Ekadashi', 'कृष्ण एकादशी'),
        parana: FastWindow(
          date: DateTime(2027, 1, 4),
          start: '07:20',
          end: '09:26',
        ),
      ),
      FastDay(
        kind: 'pradosh',
        date: DateTime(2027, 1, 5),
        paksha: 'krishna',
        name: const Named('Krishna Pradosh', 'कृष्ण प्रदोष'),
        pradoshKaal: FastWindow(
          date: DateTime(2027, 1, 5),
          start: '17:51',
          end: '20:33',
        ),
      ),
      FastDay(
        kind: 'ekadashi',
        date: DateTime(2027, 1, 18),
        paksha: 'shukla',
        name: const Named('Shukla Ekadashi', 'शुक्ल एकादशी'),
        parana: FastWindow(
          date: DateTime(2027, 1, 19),
          start: '13:45',
          end: '15:54',
        ),
      ),
      FastDay(
        kind: 'purnima',
        date: DateTime(2027, 1, 22),
        paksha: 'shukla',
        name: const Named('Purnima', 'पूर्णिमा'),
        moonrise: '18:04',
      ),
      FastDay(
        kind: 'sankashti',
        date: DateTime(2027, 1, 25),
        paksha: 'krishna',
        name: const Named('Sankashti Chaturthi', 'संकष्टी चतुर्थी'),
        moonrise: '21:26',
      ),
    ];
  }

  @override
  Future<CalendarMonth> calendarMonth(int year, int month) async {
    final original = await super.calendarMonth(year, month);
    if ((year, month) != (2027, 1)) return original;
    return CalendarMonth(
      year: year,
      month: month,
      days: [
        for (final day in original.days)
          CalendarDay(
            date: day.date,
            score: day.score,
            tithi: day.tithi,
            tithiName: day.tithiName,
            paksha: day.paksha,
            locked: day.locked,
            moon: day.date.day == 7 ? 'new' : day.moon,
            special: switch (day.date.day) {
              3 => 'special_ekadashi',
              5 => 'special_pradosh',
              _ => day.special,
            },
            festivals: day.festivals,
          ),
      ],
    );
  }

  @override
  Future<MuhurtaPreview> muhurtaPreview(
    String task, {
    int? placeId,
    String? direction,
  }) async => MuhurtaPreview.fromJson({
    'first': {
      'date': '2027-01-02',
      'rating': 'good',
      'windows': [
        {
          'start': '2027-01-02T13:11:00+05:30',
          'end': '2027-01-02T13:52:00+05:30',
          'reasons': [
            {
              'en': 'Pushya nakshatra is favourable',
              'hi': 'पुष्य नक्षत्र शुभ है',
            },
          ],
        },
      ],
      'avoid': [],
    },
    'second': null,
    'best_ahead': false,
    'more_count': 13,
    'timezone': 'Asia/Kolkata',
    'tara_applied': false,
  });
}

void main() {
  final out = Platform.environment['BUILD_28_SHOTS'];
  setUpAll(() async {
    if (out != null) {
      Directory(out).createSync(recursive: true);
      await loadFonts();
    }
  });

  testWidgets(
    'after today’s good times, Pick a date opens tomorrow and still lets you tap today',
    (tester) async {
      final api =
          FakeApi(
              json: {
                ...cardWith(date: _today),
                'times_over': true,
              },
            )
            ..sub = Subscription.free
            ..dateCheckFull = false
            ..profiles.add(
              const BirthProfile(
                id: 'p1',
                label: 'Me',
                birthDate: '1990-01-02',
                birthTime: '07:45',
                placeName: 'Pune',
                moonSign: 4,
              ),
            );
      await pumpApp(tester, api: api, now: _lateEvening);
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator).first)
            .push<void>(
              MaterialPageRoute(builder: (_) => const DateCheckPage()),
            ),
      );
      await tester.pumpAndSettle();
      expect(api.dateChecks.last.$2, DateTime(2027, 1, 2));
      expect(find.text(const Strings('en').dcTimes), findsNothing);
      expect(find.text(const Strings('en').dcBetter), findsOneWidget);
      await tapKey(tester, const ValueKey('dc-day-1-1'));
      expect(api.dateChecks.last.$2, _today);
      expect(find.text(const Strings('en').dcTimes), findsOneWidget);
    },
  );

  for (final lang in ['en', 'hi']) {
    for (final tier in ['free', 'premium', 'trial']) {
      testWidgets('$tier calendar screens at 11:38 pm ($lang)', (tester) async {
        final premium = tier != 'free';
        final api = _CalendarApi(premium: premium, trial: tier == 'trial')
          ..profiles.add(
            const BirthProfile(
              id: 'p1',
              label: 'Me',
              birthDate: '1990-01-02',
              birthTime: '07:45',
              placeName: 'Pune, Maharashtra',
              moonSign: 4,
            ),
          );
        final s = Strings(lang);
        await pumpApp(
          tester,
          api: api,
          prefs: {'lang': lang, 'rashi': 4},
          now: _lateEvening,
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );

        Future<void> capture(String name) async {
          if (out == null || tier == 'trial') return;
          Future<void> shot(String suffix) => expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile(Uri.file('$out/$name$suffix.png')),
          );
          await shot('');
          tester.view.physicalSize = const Size(360, 640);
          await tester.pumpAndSettle();
          await shot('-small');
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          await tester.pumpAndSettle();
          await shot('-large');
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.view.physicalSize = const Size(360, 800);
          await tester.pumpAndSettle();
        }

        Future<void> open(Widget page, String screen) async {
          unawaited(
            navigator.push<void>(MaterialPageRoute(builder: (_) => page)),
          );
          await tester.pumpAndSettle();
          await capture('$screen-$tier-$lang');
        }

        Future<void> close() async {
          expect(tester.takeException(), isNull);
          navigator.pop();
          await tester.pumpAndSettle();
        }

        void checkPremiumAction(String label) {
          final button = find.byType(PremiumButton);
          expect(button, premium ? findsNothing : findsOneWidget);
          expect(find.text(label), premium ? findsNothing : findsOneWidget);
          if (!premium) {
            final list = find
                .ancestor(of: button, matching: find.byType(ListView))
                .first;
            expect(
              tester.getSize(button).width,
              greaterThan(tester.getSize(list).width * .8),
            );
          }
        }

        await open(const MuhurtaPage(), 'good-timings');
        checkPremiumAction(s.goodTimingsHint);
        if (premium) {
          await tapKey(tester, const ValueKey('mu-month'));
          expect(find.byKey(const ValueKey('mu-month-title')), findsOneWidget);
          await close();
        } else {
          expect(find.text('13:11 – 13:52'), findsOneWidget);
          expect(find.textContaining(s.muPeriodOfDay(13)), findsOneWidget);
        }
        await close();

        await open(DateCheckPage(now: _today), 'pick-a-date');
        checkPremiumAction(s.offerHeadline('date_check_full').$1);
        if (premium) {
          await tapKey(tester, const ValueKey('dc-better-1-2'));
          expect(api.dateChecks.last.$2, DateTime(2027, 1, 2));
        } else {
          await tapKey(tester, const ValueKey('dc-full-locked'));
          final paywall = find.byType(OfferPaywallPage);
          expect(
            tester.widget<OfferPaywallPage>(paywall).source,
            'date_check_full',
          );
          await close();
          await tapKey(tester, const ValueKey('dc-task-marriage'));
          checkPremiumAction(s.offerHeadline('date_check_full').$1);
          await tapKey(tester, const ValueKey('dc-task-locked'));
          expect(
            tester.widget<OfferPaywallPage>(paywall).source,
            'date_check_task',
          );
          await close();
        }
        await close();

        await open(WeekPage(start: _today), 'week-ahead');
        checkPremiumAction(s.weekHint);
        expect(
          find.byIcon(Icons.lock_outline_rounded),
          premium ? findsNothing : findsWidgets,
        );
        if (!premium) {
          expect(
            tester.widget(find.byKey(const ValueKey('week-full-day'))),
            isA<TextButton>(),
          );
        } else {
          await tapKey(tester, const ValueKey('week-day-3'));
          expect(find.text(s.weekAhead), findsNothing);
          await close();
        }
        await close();
        if (!premium) {
          await open(const FastsPage(), 'fasts');
          expect(find.byType(PremiumButton), findsNothing);
          await tapKey(tester, const ValueKey('fast-pick-ekadashi'));
          await tapKey(tester, const ValueKey('fast-pick-pradosh'));
          await capture('fasts-two-picked-$lang');
          await close();
        }
      });
    }
  }
}
