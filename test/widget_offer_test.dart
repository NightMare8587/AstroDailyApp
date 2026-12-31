import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/app_moments/app_moments.dart';
import 'package:astrodaily/core/app_moments/moment_rules.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/discovery/discovery_service.dart';
import 'package:astrodaily/core/state/auth.dart' show profilesProvider;
import 'package:astrodaily/core/state/billing.dart' show isPremiumProvider;
import 'package:astrodaily/core/theme/theme.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/features/shell/shell.dart';
import 'package:astrodaily/features/widget_offer/widget_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;

class _Memory implements MomentStorage {
  _Memory();
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String v) async => value = v;
}

const _me = BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune, Maharashtra', moonSign: 4);

class _Flag extends Notifier<bool> {
  @override
  bool build() => true;
  void off() => state = false;
}

/// Today's card arrives only when the test lets it.
class _SlowToday extends FakeApi {
  _SlowToday(this.gate);
  final Completer<void> gate;
  @override
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async {
    await gate.future;
    return super.myCard(lang: lang, date: date, placeId: placeId);
  }
}

/// The home-screen widget sheet: when the app brings it up by itself, and what it does.
/// SCREENSHOTS=1 flutter test test/widget_offer_test.dart --update-goldens writes pictures to /tmp.
void main() {
  Finder k(String key) => find.byKey(ValueKey(key));
  final shots = Platform.environment['SCREENSHOTS'] == '1';

  group('when to offer', () {
    var now = DateTime(2026, 12, 1, 9);
    late _Memory memory;
    late MomentRules rules;
    setUp(() {
      now = DateTime(2026, 12, 1, 9);
      memory = _Memory();
      rules = MomentRules(() => now, memory);
    });

    test('the third open on the same day', () async {
      expect(await rules.canOfferWidget(), isFalse);
      for (final expected in [false, false, true]) {
        await rules.recordOpen();
        expect(await rules.canOfferWidget(), expected);
      }
    });

    test('the second open when it is a later day, even just after midnight', () async {
      now = DateTime(2026, 12, 1, 23, 59);
      await rules.recordOpen();
      expect(await rules.canOfferWidget(), isFalse);
      now = DateTime(2026, 12, 2, 0, 1);
      expect(await rules.canOfferWidget(), isFalse); // still the first open
      await rules.recordOpen();
      expect(await rules.canOfferWidget(), isTrue);
    });

    test('someone who opened it many times before this existed is offered it once', () async {
      memory.value = jsonEncode({'first_open': '2026-10-01T08:00:00', 'days': ['2026-10-01'], 'opens': 80});
      expect(await rules.canOfferWidget(), isTrue);
      await rules.markWidgetOffered();
      expect(await rules.canOfferWidget(), isFalse);
    });

    test('"Add" with nothing placed counts as one refusal, once, when the offer is next due', () async {
      for (var i = 0; i < 3; i++) {
        await rules.recordOpen();
      }
      int refusals() => jsonDecode(memory.value!)['widget_refusals'] as int;
      await rules.markWidgetOffered();
      await rules.markWidgetAsked();
      expect(refusals(), 0);
      now = now.add(const Duration(days: 14));
      expect(await rules.settleWidgetAdd(), isTrue);
      expect(await rules.settleWidgetAdd(), isFalse);
      expect(refusals(), 1);
      expect(await rules.canOfferWidget(), isTrue);
      await rules.markWidgetOffered();
      await rules.markWidgetAsked();
      now = now.add(const Duration(days: 14));
      await rules.settleWidgetAdd();
      expect(await rules.canOfferWidget(), isFalse); // never again
    });

    test('an "Add" that landed counts for nothing', () async {
      await rules.markWidgetAsked();
      await rules.markWidgetPlaced();
      expect(await rules.settleWidgetAdd(), isFalse);
    });

    test('a refusal waits 14 days, and the second one ends it', () async {
      for (var i = 0; i < 3; i++) {
        await rules.recordOpen();
      }
      await rules.markWidgetRefused();
      now = now.add(const Duration(days: 13, hours: 23));
      expect(await rules.canOfferWidget(), isFalse);
      now = now.add(const Duration(hours: 1));
      expect(await rules.canOfferWidget(), isTrue);
      await rules.markWidgetRefused();
      now = now.add(const Duration(days: 400));
      expect(await rules.canOfferWidget(), isFalse);
    });
  });

  Future<(FakeApi, FakeWidgetPinner, FakeWidgetBridge)> open(WidgetTester tester, {
    int opens = 5,
    String lang = 'en',
    Set<String>? onHome = const {},
    bool profile = true,
    FakeApi? api,
    bool settle = true,
    Map<String, Object> more = const {},
    bool sync = true, // false: without the app's own widget updating, which reads today's card by itself
  }) async {
    if (shots) await tester.runAsync(loadFonts);
    final a = api ?? FakeApi();
    if (profile) a.profiles.add(_me);
    final user = AppUser.fromJson({...readyUser.toJson(), 'language': lang});
    a.account = user;
    final pinner = FakeWidgetPinner()..onHome = onHome;
    final bridge = FakeWidgetBridge();
    await pumpAuthApp(
      tester,
      api: a,
      prefs: {
        'lang': lang,
        'push_prompted': true,
        'app_moments_v1': jsonEncode({'first_open': '2026-10-01T08:00:00', 'days': ['2026-10-01'], 'opens': opens - 1}),
        ...more,
      },
      settle: settle,
      store: MemoryTokenStore()..value = savedSession(user),
      overrides: [widgetPinnerProvider.overrideWithValue(pinner), if (sync) widgetBridgeProvider.overrideWithValue(bridge)],
    );
    return (a, pinner, bridge);
  }

  Future<void> wait(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    // The previews are read from disk, which the test clock does not run.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
  }

  MomentRules rulesOf(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(MaterialApp))).read(momentRulesProvider);

  // The sheet by itself, so the small size tests only the sheet and not the screen behind it.
  Future<FakeWidgetPinner> alone(WidgetTester tester, String lang, {required bool small, NotifierProvider<_Flag, bool>? premium}) async {
    if (shots) await tester.runAsync(loadFonts);
    SharedPreferences.setMockInitialValues({'lang': lang});
    final prefs = await SharedPreferences.getInstance();
    final pinner = FakeWidgetPinner(supported: false);
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = small ? const Size(960, 1700) : const Size(1170, 2532);
    addTearDown(tester.view.reset);
    if (small) {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        analyticsProvider.overrideWithValue(RecordingAnalytics()),
        widgetPinnerProvider.overrideWithValue(pinner),
        profilesProvider.overrideWith((ref) async => const [_me]),
        premium == null ? isPremiumProvider.overrideWithValue(true) : isPremiumProvider.overrideWith((ref) => ref.watch(premium)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Scaffold(
          backgroundColor: Night.night950,
          body: Builder(builder: (context) => TextButton(onPressed: () => showWidgetSheet(context, source: 'me'), child: const Text('open'))),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    return pinner;
  }

  testWidgets('comes up after Today has loaded, with both widgets, and adds the chosen one', (tester) async {
    final (_, pinner, bridge) = await open(tester);
    expect(find.byType(AddWidgetSheet), findsNothing);
    await wait(tester);
    expect(find.text('Your day on your home screen'), findsOneWidget);
    expect(find.text('See it without opening the app.'), findsOneWidget);
    expect(k('widget-option-day'), findsOneWidget);
    // "Colour and more" is first and already picked.
    expect(find.descendant(of: k('widget-option-colour'), matching: find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
    expect(tester.getTopLeft(k('widget-option-colour')).dx, lessThan(tester.getTopLeft(k('widget-option-day')).dx));
    await tester.ensureVisible(k('widget-option-planets')); // swiped into view
    await tester.pumpAndSettle();
    await tester.tap(k('widget-option-planets'));
    await tester.pumpAndSettle();
    await tester.tap(k('widget-add'));
    await tester.pumpAndSettle();
    expect(pinner.asked, ['planets']);
    expect(bridge.planetUpdates, isNotEmpty); // drawn now, not on a later launch
    expect(find.byType(AddWidgetSheet), findsNothing);
    expect(await rulesOf(tester).canOfferWidget(), isFalse);
    expect(analyticsLog.events, containsAll(['widget_offer_view {source: auto}', 'widget_add_requested {widget: planets, source: auto}']));
  });

  testWidgets('not now and closing each count as a refusal; opened from Me it does not', (tester) async {
    await open(tester);
    await wait(tester);
    await tester.tap(k('widget-later'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    String stored() => container.read(sharedPreferencesProvider).getString('app_moments_v1')!;
    expect(jsonDecode(stored())['widget_refusals'], 1);

    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-add-widget'));
    await tester.pumpAndSettle();
    expect(find.byType(AddWidgetSheet), findsOneWidget);
    await tester.tap(k('widget-later'));
    await tester.pumpAndSettle();
    expect(jsonDecode(stored())['widget_refusals'], 1);
  });

  testWidgets('Back closes it and counts', (tester) async {
    await open(tester);
    await wait(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    expect(jsonDecode(container.read(sharedPreferencesProvider).getString('app_moments_v1')!)['widget_refusals'], 1);
  });

  for (final (name, opens, onHome, profile) in [
    ('on the first open', 1, <String>{}, true),
    ('when one of our widgets is already placed', 5, {'planets'}, true),
    ('when the phone cannot say which are placed', 5, null, true),
    ('without birth details, as the widgets would stay empty', 5, <String>{}, false),
  ]) {
    testWidgets('stays away $name', (tester) async {
      await open(tester, opens: opens, onHome: onHome, profile: profile);
      await wait(tester);
      expect(find.byType(AddWidgetSheet), findsNothing);
    });
  }

  testWidgets('stays away from another tab', (tester) async {
    await open(tester);
    await tester.tap(k('tab-1'));
    await tester.pumpAndSettle();
    await wait(tester);
    expect(find.byType(AddWidgetSheet), findsNothing);
  });

  testWidgets('stays away while a page is over the app, and comes once it is closed', (tester) async {
    await open(tester);
    final navigator = Navigator.of(tester.element(find.byType(Shell)));
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on top')))));
    await tester.pumpAndSettle();
    await wait(tester);
    await wait(tester);
    expect(find.text('on top'), findsOneWidget);
    expect(find.byType(AddWidgetSheet), findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    await wait(tester);
    expect(find.byType(AddWidgetSheet), findsOneWidget);
  });

  testWidgets('waits for a slow Today', (tester) async {
    final card = Completer<void>();
    await open(tester, api: _SlowToday(card), settle: false);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(milliseconds: 300));
    }
    // Dhruv's bubble came while Today was loading, and it is not to be talked over. Put it away.
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    await container.read(discoveryProvider.notifier).dismissBubble();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(AddWidgetSheet), findsNothing); // still loading
    card.complete();
    await tester.pumpAndSettle();
    await wait(tester);
    expect(find.byType(AddWidgetSheet), findsOneWidget);
  });

  testWidgets('never asks for a card while the city is still to be asked', (tester) async {
    final (api, _, _) = await open(tester, more: {'city_asked': false}, sync: false);
    await wait(tester);
    await wait(tester);
    expect(k('city-search'), findsOneWidget);
    expect(find.byType(AddWidgetSheet), findsNothing);
    expect(api.log.where((c) => c.toLowerCase().contains('card')), isEmpty);
  });

  testWidgets('"Add" on the sheet the app brought up is remembered until a widget is seen', (tester) async {
    await open(tester);
    await wait(tester);
    await tester.tap(k('widget-add'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    final stored = jsonDecode(container.read(sharedPreferencesProvider).getString('app_moments_v1')!);
    expect((stored['widget_add_pending'], stored['widget_refusals']), (true, 0));
  });

  testWidgets('if the picked widget leaves the list, the first one is shown and added', (tester) async {
    final premium = NotifierProvider<_Flag, bool>(_Flag.new);
    final pinner = await alone(tester, 'en', small: false, premium: premium);
    await tester.ensureVisible(k('widget-option-planets'));
    await tester.pumpAndSettle();
    await tester.tap(k('widget-option-planets'));
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(AddWidgetSheet))).read(premium.notifier).off();
    await tester.pumpAndSettle();
    expect(k('widget-option-planets'), findsNothing);
    expect(find.descendant(of: k('widget-option-colour'), matching: find.byIcon(Icons.check_circle_rounded)), findsOneWidget);
    await tester.tap(k('widget-add'));
    await tester.pumpAndSettle();
    expect(pinner.asked, ['colour']);
  });

  testWidgets('adding "Colour and more" draws its days at once', (tester) async {
    final (_, pinner, bridge) = await open(tester);
    await wait(tester);
    await tester.tap(k('widget-add'));
    await tester.pumpAndSettle();
    expect(pinner.asked, ['colour']);
    expect(bridge.colourUpdates, isNotEmpty);
  });

  testWidgets('without birth details, "Colour and more" is not offered from Me', (tester) async {
    await open(tester, profile: false);
    await tester.tap(k('tab-4'));
    await tester.pumpAndSettle();
    await tapKey(tester, const ValueKey('me-add-widget'));
    await tester.pumpAndSettle();
    expect(find.byType(AddWidgetSheet), findsOneWidget);
    expect(k('widget-option-colour'), findsNothing);
    expect(k('widget-option-day'), findsOneWidget);
  });

  testWidgets('without Premium or a birth time the planet widget is not offered', (tester) async {
    final api = FakeApi()..sub = const Subscription(premium: false, provider: 'google');
    await open(tester, api: api);
    await wait(tester);
    expect(k('widget-option-colour'), findsOneWidget);
    expect(k('widget-option-day'), findsOneWidget);
    expect(k('widget-option-planets'), findsNothing);
  });

  for (final lang in ['en', 'hi']) {
    for (final small in [false, true]) {
      testWidgets('fits, and shows the manual steps when the phone cannot add it: $lang${small ? ', 320 wide with 200% text' : ''}', (tester) async {
        final pinner = await alone(tester, lang, small: small);
        expect(tester.takeException(), isNull);
        final name = 'sheet_$lang${small ? '_small' : ''}';
        if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('/tmp/astrodaily-choices-shots/$name.png')));
        await tester.tap(k('widget-add'));
        await tester.pumpAndSettle();
        expect(pinner.asked, ['colour']);
        expect(k('widget-manual'), findsOneWidget);
        expect(tester.takeException(), isNull);
        if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('/tmp/astrodaily-choices-shots/${name}_manual.png')));
      });
    }
  }
}
