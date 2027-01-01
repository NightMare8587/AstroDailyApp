import 'dart:async';

import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/muhurta.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/theme/starry_background.dart';
import 'package:astrodaily/features/calendar/muhurta_page.dart';
import 'package:astrodaily/features/premium/paywall_page.dart';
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

  final MuhurtaPreview answer;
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
      expect(k('muhurta-preview-second'), findsOneWidget);
      expect(k('muhurta-preview-best-ahead'), findsOneWidget);
      expect(find.text('10:12 – 11:40'), findsOneWidget);
      expect(find.text('in the morning · The weekday favours travel'), findsOneWidget);
      expect(find.text('15:17–16:23'), findsNothing);
      expect(find.text('15:17 – 16:23'), findsNothing);
      expect(find.text('Another reason'), findsNothing);
      expect(find.text('••:•• – ••:••'), findsNothing);
      expect(find.text('Still locked'), findsOneWidget);
      expect(find.text('Time for Sunday, 31 December'), findsOneWidget);
      expect(find.text('7 more good days'), findsOneWidget);
      expect(find.text('Choghadiya and Rahu Kaal'), findsOneWidget);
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

      for (final key in [
        'muhurta-preview-second',
        'muhurta-preview-best-ahead',
        'muhurta-preview-unlock',
      ]) {
        await tapKey(tester, ValueKey(key));
        expect(
          tester.widget<PaywallPage>(find.byType(PaywallPage)).source,
          'muhurta',
        );
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await tester.pumpAndSettle();
      }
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

  testWidgets(
    'an empty preview hides the best teaser and count but keeps sticky Premium',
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
      expect(find.textContaining('more good day'), findsNothing);
      expect(find.text('Still locked'), findsOneWidget);
      expect(find.text('Choghadiya and Rahu Kaal'), findsOneWidget);
      expect(k('muhurta-preview-unlock'), findsOneWidget);
      final unlockRect = tester.getRect(k('muhurta-preview-unlock'));
      final askRect = tester.getRect(k('ask-bar'));
      expect(unlockRect.bottom, lessThanOrEqualTo(askRect.top));
    },
  );

  testWidgets(
    'sticky unlock stays pinned above Ask bar while scrolling and keeps the last row clear',
    (tester) async {
      final api = _PreviewApi();
      await openMuhurta(tester, api: api);

      final beforeUnlock = tester.getRect(k('muhurta-preview-unlock'));
      final askRect = tester.getRect(k('ask-bar'));
      expect(beforeUnlock.bottom, lessThanOrEqualTo(askRect.top));

      await tester.scrollUntilVisible(
        k('muhurta-preview-premium'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      final afterUnlock = tester.getRect(k('muhurta-preview-unlock'));
      expect(afterUnlock, beforeUnlock);
      final listRect = tester.getRect(k('muhurta-preview-premium'));
      expect(listRect.bottom, lessThanOrEqualTo(afterUnlock.top));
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
      expect(starsBehind('muhurta-preview-unlock'), findsOneWidget);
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
          expect(unlock, findsOneWidget);
          final verticalScroll = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          final pos = tester.state<ScrollableState>(verticalScroll).position;
          pos.jumpTo(pos.maxScrollExtent);
          await tester.pumpAndSettle();
          expect(
            tester.getRect(k('muhurta-preview-premium')).bottom,
            lessThanOrEqualTo(tester.getRect(unlock).top),
          );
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
    expect(textsAtWeight(FontWeight.w800), ['10:12 – 11:40']);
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
