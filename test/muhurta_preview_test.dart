import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/muhurta.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/starry_background.dart';
import 'package:astrodaily/features/calendar/muhurta_page.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/features/premium/premium_button.dart';
import 'package:astrodaily/features/today/window_clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'muhurta_test.dart' show k, openMuhurta;

Map<String, Object?> _previewJson() => {
  'first': {
    'date': '2090-12-29',
    'rating': 'good',
    'windows': [
      {
        'start': '2090-12-29T10:12:00+05:30',
        'end': '2090-12-29T11:40:00+05:30',
        'reasons': [
          {
            'en': 'The weekday favours travel',
            'hi': 'इस वार में यात्रा अनुकूल है',
          },
        ],
      },
      {
        'start': '2090-12-29T15:17:00+05:30',
        'end': '2090-12-29T16:23:00+05:30',
        'reasons': [
          {'en': 'Another reason', 'hi': 'एक और कारण'},
        ],
      },
    ],
    'avoid': [],
  },
  'second': {'date': '2090-12-31', 'rating': 'good'},
  'best_ahead': true,
  'more_count': 7,
  'timezone': 'Asia/Kolkata',
  'tara_applied': true,
};

class _PreviewApi extends FakeApi {
  _PreviewApi({MuhurtaPreview? preview})
    : answer = preview ?? MuhurtaPreview.fromJson(_previewJson()) {
    sub = const Subscription(premium: false, provider: 'fake');
  }

  MuhurtaPreview answer;
  final previews = <(String, int?, String?)>[];
  ApiException? error;
  Completer<MuhurtaPreview>? pending;

  @override
  Future<MuhurtaPreview> muhurtaPreview(
    String task, {
    int? placeId,
    String? direction,
  }) async {
    previews.add((task, placeId, direction));
    if (error case final error?) throw error;
    if (pending case final pending?) return pending.future;
    return answer;
  }
}

class _Subscription extends SubscriptionController {
  _Subscription(this.premium);
  final bool premium;

  @override
  Future<Subscription> build() async =>
      Subscription(premium: premium, provider: 'fake');
}

Future<void> _standalone(
  WidgetTester tester,
  FakeApi api, {
  bool premium = false,
  String lang = 'en',
  DateTime Function()? clock,
}) async {
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues({'lang': lang});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        subscriptionProvider.overrideWith(() => _Subscription(premium)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (clock != null) nowProvider.overrideWithValue(clock),
      ],
      child: const MaterialApp(themeMode: ThemeMode.dark, home: MuhurtaPage()),
    ),
  );
}

void main() {
  testWidgets(
    'free preview shows only the first window, reminds for it, and uses the existing lock path',
    (tester) async {
      final api = _PreviewApi();
      await openMuhurta(tester, api: api);
      expect(api.previews, [('travel', null, null)]);
      expect(api.muhurtaCalls, isEmpty);
      expect(api.muhurtaDayCalls, isEmpty);
      expect(k('muhurta-preview-first'), findsOneWidget);
      expect(k('muhurta-preview-second'), findsNothing);
      expect(k('muhurta-preview-best-ahead'), findsNothing);
      expect(find.text('10:12 – 11:40'), findsOneWidget);
      expect(find.text('in the morning · The weekday favours travel'), findsOneWidget);
      expect(find.text('15:17–16:23'), findsNothing);
      expect(find.text('15:17 – 16:23'), findsNothing);
      expect(find.text('Another reason'), findsNothing);
      expect(find.text('••:•• – ••:••'), findsNothing);
      expect(find.text('Still locked'), findsNothing);
      expect(find.text('Time for Sunday, 31 December'), findsNothing);
      expect(find.text('8 more good days'), findsOneWidget);
      expect(find.text('Choghadiya and Rahu Kaal'), findsNothing);
      expect(k('mu-now'), findsNothing);
      expect(k('mu-month'), findsNothing);

      await tapKey(tester, const ValueKey('mu-remind'));
      final reminder = reminderLog.scheduled.singleWhere(
        (entry) => entry.body == '10:12–11:40',
      );
      expect(
        reminder.at.toUtc(),
        DateTime.parse('2090-12-29T09:57:00+05:30').toUtc(),
      );

      await tapKey(tester, const ValueKey('muhurta-preview-unlock'));
      expect(tester.widget<OfferPaywallPage>(find.byType(OfferPaywallPage)).source, 'muhurta');
    },
  );

  testWidgets('all task and location controls use the preview API on Free', (
    tester,
  ) async {
    final api = _PreviewApi();
    await openMuhurta(tester, api: api);
    await tapKey(tester, const ValueKey('muhurta-direction'));
    await tapKey(tester, const ValueKey('direction-south'));
    expect(api.previews.last, ('travel', null, 'south'));
    await tapKey(tester, const ValueKey('muhurta-place'));
    await tester.enterText(k('city-search'), 'pune');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Pune').first);
    await tester.pumpAndSettle();
    expect(api.previews.last, ('travel', pune.id, 'south'));
    for (final task in ['business', 'vehicle', 'housewarming', 'property']) {
      await tapKey(tester, ValueKey('task-$task'));
      expect(api.previews.last, (task, pune.id, null));
    }
    expect(api.muhurtaDayCalls, isEmpty);
    expect(api.muhurtaCalls, isEmpty);
  });

  for (final (lang, afternoon) in [
    ('en', 'in the afternoon · Another reason'),
    ('hi', 'दोपहर में · एक और कारण'),
  ]) {
    testWidgets('preview uses the event city hour and advances after its last window ($lang)', (tester) async {
      var now = DateTime.parse('2090-12-29T12:00:00+05:30');
      final api = _PreviewApi();
      await _standalone(tester, api, lang: lang, clock: () => now);
      await tester.pumpAndSettle();
      expect(find.text('10:12 – 11:40'), findsNothing);
      expect(find.text('15:17 – 16:23'), findsOneWidget);
      expect(find.text(afternoon), findsOneWidget);
      expect(find.byType(PremiumButton), findsOneWidget);

      final nextDay = _previewJson();
      nextDay['first'] = {
        'date': '2090-12-30',
        'rating': 'good',
        'windows': [
          {
            'start': '2090-12-30T13:11:00+05:30',
            'end': '2090-12-30T13:52:00+05:30',
            'reasons': [],
          },
        ],
        'avoid': [],
      };
      api.answer = MuhurtaPreview.fromJson(nextDay);
      now = DateTime.parse('2090-12-29T23:38:00+05:30');
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      expect(api.previews, hasLength(2));
      expect(find.text('15:17 – 16:23'), findsNothing);
      expect(find.text('13:11 – 13:52'), findsOneWidget);
    });

    testWidgets('a stale preview never advertises a finished time ($lang)', (tester) async {
      final now = DateTime.parse('2090-12-29T23:38:00+05:30');
      await _standalone(tester, _PreviewApi(), lang: lang, clock: () => now);
      await tester.pumpAndSettle();
      expect(k('muhurta-preview-first'), findsNothing);
      expect(k('mu-remind'), findsNothing);
      expect(k('muhurta-preview-empty'), findsOneWidget);
      expect(find.byType(PremiumButton), findsNothing);
    });
  }

  testWidgets('the free Dhruv note only includes the visible guidance', (
    tester,
  ) async {
    final api = _PreviewApi();
    await openMuhurta(tester, api: api);
    await tapKey(tester, const ValueKey('ask-bar'));
    final topic = await sendTopicStarter(tester, api);
    expect(topic.source, 'calendar');
    expect(topic.note, contains('29 December'));
    expect(topic.note, contains('10:12–11:40'));
    expect(topic.note, isNot(contains('31 December')));
    expect(topic.note, isNot(contains('15:17')));
    expect(topic.note, isNot(contains('Another reason')));
  });

  testWidgets('the last good day still shows its window and hides the offer', (tester) async {
    final onlyDay = _previewJson()
      ..['more_count'] = 0
      ..['best_ahead'] = false
      ..['second'] = null;
    await _standalone(tester, _PreviewApi(preview: MuhurtaPreview.fromJson(onlyDay)));
    await tester.pumpAndSettle();
    expect(k('muhurta-preview-first'), findsOneWidget);
    expect(k('mu-remind'), findsOneWidget);
    expect(find.byType(PremiumButton), findsNothing);
  });

  testWidgets(
    'an empty preview omits the Premium offer',
    (tester) async {
      await openMuhurta(
        tester,
        api: _PreviewApi(
          preview: const MuhurtaPreview(
            first: null,
            second: null,
            bestAhead: false,
            moreCount: 0,
            timezone: 'Asia/Kolkata',
            taraApplied: false,
          ),
        ),
      );
      expect(k('muhurta-preview-empty'), findsOneWidget);
      expect(k('muhurta-preview-first'), findsNothing);
      expect(k('muhurta-preview-second'), findsNothing);
      expect(k('muhurta-preview-best-ahead'), findsNothing);
      expect(find.text('See more good days for this'), findsNothing);
      expect(find.text('Still locked'), findsNothing);
      expect(find.text('Choghadiya and Rahu Kaal'), findsNothing);
      expect(k('muhurta-preview-unlock'), findsNothing);
    },
  );

  testWidgets(
    'the only Premium hint is in the scroll after the free day',
    (tester) async {
      final api = _PreviewApi();
      await openMuhurta(tester, api: api);
      final hint = k('muhurta-preview-unlock');
      await tester.ensureVisible(hint);
      expect(hint, findsOneWidget);
      expect(tester.getTopLeft(hint).dy, greaterThanOrEqualTo(tester.getBottomLeft(k('muhurta-preview-first')).dy));
      expect(tester.getBottomLeft(hint).dy, lessThanOrEqualTo(tester.getTopLeft(k('ask-bar')).dy));
    },
  );

  testWidgets(
    'preview loading and transient failure keep the sky, hide sticky unlock, and allow a retry',
    (tester) async {
      final api = _PreviewApi()..pending = Completer<MuhurtaPreview>();
      await _standalone(tester, api);
      await tester.pump();
      Finder starsBehind(String key) =>
          find.ancestor(of: k(key), matching: find.byType(StarryBackground));
      expect(starsBehind('muhurta-loading'), findsOneWidget);
      expect(k('muhurta-preview-unlock'), findsNothing);
      api.pending!.completeError(ApiException('network'));
      api.pending = null;
      await tester.pumpAndSettle();
      expect(starsBehind('muhurta-locked'), findsOneWidget);
      expect(k('muhurta-preview-unlock'), findsNothing);
      expect(k('muhurta-preview-retry'), findsOneWidget);
      await tapKey(tester, const ValueKey('muhurta-preview-retry'));
      expect(starsBehind('muhurta-preview-first'), findsOneWidget);
      expect(k('muhurta-preview-unlock').hitTestable(), findsOneWidget);
      expect(
        tester.widget<AppBar>(find.byType(AppBar)).backgroundColor,
        Colors.transparent,
      );
      expect(api.previews.length, 2);
    },
  );

  testWidgets('premium hides sticky unlock button', (tester) async {
    await openMuhurta(tester, api: FakeApi());
    expect(k('muhurta-preview-unlock'), findsNothing);
  });

  for (final premium in [false, true]) {
    testWidgets(
      '${premium ? 'Premium' : 'Free'} stays scrollable at 320 px and 200% Hindi text',
      (tester) async {
        tester.view.physicalSize = const Size(320, 565);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _standalone(
          tester,
          premium ? FakeApi() : _PreviewApi(),
          premium: premium,
          lang: 'hi',
        );
        await tester.pumpAndSettle();
        if (premium) {
          await tapKey(tester, const ValueKey('mu-month'));
          expect(k('mu-month-title'), findsOneWidget);
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            k('mu-tonight'),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tapKey(tester, const ValueKey('mu-tonight'));
          final end = k('mu-panchang');
          await tester.scrollUntilVisible(
            end,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          expect(end, findsOneWidget);
        } else {
          final unlock = k('muhurta-preview-unlock');
          final verticalScroll = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          if (unlock.evaluate().isEmpty) await tester.scrollUntilVisible(unlock, 120, scrollable: verticalScroll);
          await tester.ensureVisible(unlock);
          await tester.pumpAndSettle();
          expect(unlock.hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('text weights restrict w800 to the single main answer on free and premium Muhurta', (tester) async {
    await _standalone(tester, _PreviewApi(), premium: false);
    await tester.pumpAndSettle();
    List<String> textsAtWeight(FontWeight w) => [
      for (final t in tester.widgetList<Text>(find.byType(Text)))
        if (t.style?.fontWeight == w) t.data ?? t.textSpan?.toPlainText() ?? '',
    ];
    expect(textsAtWeight(FontWeight.w800), ['10:12 – 11:40', 'See more good days for this']);
    expect(textsAtWeight(FontWeight.w700), isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _standalone(tester, FakeApi(), premium: true);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      k('mu-best'),
      200,
      scrollable: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    );
    expect(textsAtWeight(FontWeight.w800), ['09:30–10:45']);
    expect(textsAtWeight(FontWeight.w700), isEmpty);
  });
}
