import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:astrodaily/core/api/daily_cards.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/i18n/strings.dart';
import 'package:astrodaily/core/theme/theme.dart';
import 'package:astrodaily/core/theme/tokens.dart';
import 'package:astrodaily/core/state/providers.dart';
import 'package:astrodaily/core/widget/colour_widget_card.dart';
import 'package:astrodaily/core/widget/widget_background.dart';
import 'package:astrodaily/core/widget/widget_store.dart';
import 'package:astrodaily/features/today/for_today_row.dart';
import 'package:astrodaily/features/widget_offer/home_widgets.dart';
import 'package:astrodaily/core/api/day_window.dart';
import 'package:astrodaily/core/state/auth.dart';
import 'package:astrodaily/core/widget/widget_card.dart';
import 'package:astrodaily/features/today/window_clock.dart' show nowProvider;
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/features/today/today_screen.dart' show DayCardBody;
import 'package:astrodaily/features/today/widgets.dart' show TimeTile;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';
import 'screens_test.dart' show loadFonts;
import 'widget_background_test.dart' show MemoryConfigStore, config, json;

/// SCREENSHOTS=1 flutter test test/daily_cards_test.dart --update-goldens writes pictures to /tmp/astrodaily-daily-shots,
/// and PREVIEW=1 draws the widget picker's preview again.
final shots = Platform.environment['SCREENSHOTS'] == '1';
const dir = '/tmp/astrodaily-daily-shots';

final fixture = jsonDecode(File('test/fixtures/daily_days.json').readAsStringSync()) as Map<String, dynamic>;
final days = DailyDay.listFrom(fixture);
List<dynamic> cardsJson([int day = 0]) => (fixture['days'] as List)[day]['cards'] as List;

/// The kinds shown: of the day's good times only one is.
const kinds = ['colour', 'good_time', 'food', 'travel', 'hair'];

/// Today with the server's cards on it.
class DailyApi extends FakeApi {
  DailyApi(this.cards);
  Object? cards; // what the server sends; null = an older server
  List<TimeWindow>? best; // the card's own good times, when a test sets them

  DayCard _with(DayCard c) => DayCard(
        date: c.date, rashi: c.rashi, rashiName: c.rashiName, score: c.score, areas: c.areas, dos: c.dos, donts: c.donts,
        best: best ?? c.best, avoid: c.avoid, panchang: c.panchang, placeName: c.placeName, translated: c.translated,
        textLanguage: c.textLanguage, disclaimer: c.disclaimer, windowsLocked: c.windowsLocked,
        dailyCards: DailyCard.listFrom(cards),
      );

  @override
  Future<DayCard> rashiCard({required int rashi, required String lang, DateTime? date, int? placeId}) async =>
      _with(await super.rashiCard(rashi: rashi, lang: lang, date: date, placeId: placeId));

  @override
  Future<DayCard> myCard({required String lang, DateTime? date, int? placeId}) async =>
      _with(await super.myCard(lang: lang, date: date, placeId: placeId));
}

Finder k(String key) => find.byKey(ValueKey(key));

void screen(WidgetTester tester, {bool small = false}) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = small ? const Size(960, 1920) : const Size(1170, 2532);
  addTearDown(tester.view.reset);
  if (small) {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
}

Future<DailyApi> today(WidgetTester tester, {Object? cards = const Object(), String lang = 'en'}) async {
  if (shots) await tester.runAsync(loadFonts);
  final api = DailyApi(cards is List || cards == null ? cards : cardsJson());
  await pumpApp(tester, api: api, prefs: {'rashi': 4, 'lang': lang, 'push_prompted': true});
  screen(tester); // after pumpApp, which sets its own size
  await tester.pumpAndSettle();
  return api;
}

/// The row by itself, on a 320 wide phone with 200% text.
Future<void> alone(WidgetTester tester, String lang, List<DailyCard> cards) async {
  analyticsLog = RecordingAnalytics();
  if (shots) await tester.runAsync(loadFonts);
  SharedPreferences.setMockInitialValues({'lang': lang});
  final prefs = await SharedPreferences.getInstance();
  screen(tester, small: true);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      analyticsProvider.overrideWithValue(analyticsLog),
      nowProvider.overrideWithValue(() => DateTime(2026, 12, 31, 6)),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        backgroundColor: Night.night950,
        body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [ForTodayRow(cards: cards, lang: lang)])),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> toRow(WidgetTester tester) async {
  await tester.scrollUntilVisible(k('for-today'), 200, scrollable: find.byType(Scrollable).first);
  await Scrollable.ensureVisible(tester.element(k('for-today')), alignment: .3);
  await tester.pumpAndSettle();
}

Future<void> swipe(WidgetTester tester) async {
  await tester.fling(k('for-today-scroll'), const Offset(-200, 0), 800);
  await tester.pumpAndSettle();
}

Future<void> shot(WidgetTester tester, String name) async {
  if (shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile(Uri.file('$dir/$name.png')));
}

ProviderContainer containerOf(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

double left(WidgetTester tester, String key) => tester.getTopLeft(k(key)).dx;

int swipes() => analyticsLog.events.where((e) => e.startsWith('daily_cards_swiped')).length;

void main() {
  setUpAll(initializeDateFormatting);

  for (final lang in ['en', 'hi']) {
    testWidgets('the row is below "Coming up for you", one card at a time with the next peeking in ($lang)', (tester) async {
      await today(tester, lang: lang);
      await toRow(tester);
      expect(find.text(Strings(lang).forToday), findsOneWidget);
      expect(find.text(days[0].cards[0].title.of(lang)), findsOneWidget);
      expect(find.text(days[0].cards[0].note.of(lang)), findsOneWidget);
      final row = tester.getRect(k('for-today'));
      expect(row.top, greaterThanOrEqualTo(tester.getBottomLeft(k('explore-tile-muhurta')).dy));
      final order = [for (final kind in kinds) left(tester, 'daily-$kind')];
      expect(order, [...order]..sort());
      expect(tester.getRect(k('daily-good_time')).left, lessThan(390)); // peeking in
      expect(tester.takeException(), isNull);
      await shot(tester, 'today_$lang');

      await swipe(tester);
      expect(left(tester, 'daily-good_time'), closeTo(16, .5));
      await shot(tester, 'swiped_$lang');
      for (final kind in ['food', 'travel']) {
        await swipe(tester);
        expect(left(tester, 'daily-$kind'), closeTo(16, .5));
        await shot(tester, '${kind}_$lang');
      }
      for (var i = 0; i < 2; i++) {
        await swipe(tester);
      }
      expect(tester.getRect(k('daily-hair')).right, closeTo(374, .5));
      await shot(tester, 'last_$lang');
      expect(tester.takeException(), isNull);
    });

    testWidgets('320 wide with 200% text: every word is there ($lang)', (tester) async {
      await alone(tester, lang, days[0].cards);
      expect(tester.takeException(), isNull);
      for (final c in cardsAt(days[0].cards, DateTime(2026, 12, 31), DateTime(2026, 12, 31, 6))) {
        for (final text in [c.title.of(lang), c.note.of(lang)]) {
          final paragraph = tester.renderObject<RenderParagraph>(find.text(text));
          expect(paragraph.didExceedMaxLines, isFalse);
          final card = tester.getRect(k('daily-${c.kind}'));
          final words = tester.getRect(find.text(text));
          expect(card.contains(words.topLeft) && card.contains(words.bottomRight - const Offset(1, 1)), isTrue, reason: text);
        }
      }
      await shot(tester, 'small_$lang');
      await swipe(tester);
      expect(left(tester, 'daily-good_time'), closeTo(16, .5));
      await shot(tester, 'small_swiped_$lang');
      for (var i = 0; i < 3; i++) {
        await swipe(tester);
      }
      expect(tester.getRect(k('daily-hair')).right, closeTo(304, .5));
      expect(tester.takeException(), isNull);
      await shot(tester, 'small_last_$lang');
    });
  }

  testWidgets('read only: nothing in it can be tapped, and a screen reader gets both lines', (tester) async {
    final handle = tester.ensureSemantics();
    await today(tester);
    await toRow(tester);
    for (final type in [InkWell, GestureDetector, IconButton]) {
      expect(find.descendant(of: find.byType(ForTodayRow), matching: find.byType(type)).evaluate().where((e) {
        final w = e.widget;
        return w is! GestureDetector || w.onTap != null;
      }), isEmpty, reason: '$type');
    }
    final node = tester.getSemantics(k('daily-colour'));
    expect(node.getSemanticsData().label, '${days[0].cards[0].title.en}\n${days[0].cards[0].note.en}');
    expect(node.getSemanticsData().hasAction(ui.SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('a card the day does not have is left out', (tester) async {
    await today(tester, cards: [for (final c in cardsJson()) if (c['kind'] == 'colour' || c['kind'] == 'food') c]);
    await toRow(tester);
    expect(k('daily-colour'), findsOneWidget);
    expect(k('daily-food'), findsOneWidget);
    for (final kind in ['good_time', 'travel', 'hair']) {
      expect(k('daily-$kind'), findsNothing);
    }
  });

  for (final (name, cards) in [
    ('an older server sends nothing', null),
    ('the list is empty', <dynamic>[]),
    ('the cards are not what we expect', <dynamic>['x', {'kind': 'colour'}, {'kind': 'new_kind', 'title': {'en': 'a'}, 'note': {'en': 'b'}, 'value': {'en': 'c'}}]),
  ]) {
    testWidgets('no row when $name, and Today is as before', (tester) async {
      await today(tester, cards: cards);
      expect(k('today-headline'), findsOneWidget);
      await tester.scrollUntilVisible(k('explore-tile-fasts'), 200, scrollable: find.byType(Scrollable).first);
      expect(k('for-today'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the row is for today only', (tester) async {
    await today(tester);
    await toRow(tester);
    expect(k('for-today'), findsOneWidget);
    containerOf(tester).read(dayOffsetProvider.notifier).set(1);
    await tester.pumpAndSettle();
    expect(k('for-today'), findsNothing);
  });

  testWidgets('a swipe is counted once a visit, with nothing about the person', (tester) async {
    await today(tester);
    await toRow(tester);
    expect(swipes(), 0);
    await swipe(tester);
    await swipe(tester);
    expect(analyticsLog.events.where((e) => e.startsWith('daily_cards')), ['daily_cards_swiped']);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await swipe(tester);
    expect(swipes(), 2);
  });

  group('the widget', () {
    test('its words, in both languages, and only the cards the day has', () {
      final en = colourWidgetDays(days, 'en').first;
      expect((en.isoDate, en.from, en.dateText, en.headline, en.swatch), ('2026-12-31', '0000', 'Thursday, 31 Dec', 'Wear yellow', 'yellow'));
      expect(en.cells.map((c) => '${c.label}: ${c.value}'), ['Good time: 07:13–08:31', 'Skip today: Coconut', 'Travel: Avoid south', 'Hair and nails: Not today']);
      final hi = colourWidgetDays(days, 'hi').first;
      expect((hi.headline, hi.cells[0].label, hi.cells[1].label, hi.cells[1].value), ('पीला पहनें', 'शुभ समय', 'आज न खाएँ', 'नारियल'));
      final monday = colourWidgetDays(days, 'en').where((d) => d.isoDate == '2027-01-04').first;
      expect(monday.cells.map((c) => c.kind), ['good_time', 'food', 'travel']);
      expect(colourWidgetDays([DailyDay(date: '2026-12-31', cards: days[0].cards.where((c) => c.kind != 'colour').toList())], 'en'), isEmpty);
    });

    test('the good time moves on when one ends, to the one "Best time today" shows', () {
      final pictures = colourWidgetDays(days.sublist(0, 1), 'en');
      expect(pictures.map((p) => p.name), ['2026-12-31_0000', '2026-12-31_0831', '2026-12-31_1734']);
      String? good(ColourWidgetData d) => d.cells.where((c) => c.kind == 'good_time').firstOrNull?.value;
      expect(pictures.map(good), ['07:13–08:31', '16:16–17:34', null]); // the last: none left, so the card is left out
    });

    Future<ui.Image> drawn(WidgetTester tester, ColourWidgetData d) async {
      final png = await renderColourWidgetCard(d);
      final codec = await ui.instantiateImageCodec(png);
      return (await codec.getNextFrame()).image;
    }

    testWidgets('is drawn 950 by 500, with one, three or four cards and in Hindi', (tester) async {
      await tester.runAsync(() async {
        await loadFonts();
        final data = {
          'widget_en': colourWidgetDays(days, 'en').first,
          'widget_hi': colourWidgetDays(days, 'hi').first,
          'widget_three': colourWidgetDays(days, 'en').where((d) => d.isoDate == '2027-01-04').first,
          'widget_long_hi': colourWidgetDays(days, 'hi').where((d) => d.isoDate == '2027-01-02').first,
          'widget_two': colourWidgetDays([DailyDay(date: days[0].date, cards: [for (final c in days[0].cards) if (c.kind == 'colour' || c.kind == 'food' || c.kind == 'travel') c])], 'en').first,
          'widget_one': colourWidgetDays([DailyDay(date: days[0].date, cards: days[0].cards.sublist(0, 1))], 'en').first,
        };
        for (final MapEntry(key: name, value: d) in data.entries) {
          final image = await drawn(tester, d);
          expect((image.width, image.height), (950, 500));
          if (shots) await File('$dir/$name.png').create(recursive: true).then((f) async => f.writeAsBytes(await renderColourWidgetCard(d)));
        }
        if (Platform.environment['PREVIEW'] == '1') {
          await File(homeWidgets.first.preview).writeAsBytes(await renderColourWidgetCard(data['widget_en']!));
          await File(homeWidgets.first.previewHi!).create(recursive: true).then((f) async => f.writeAsBytes(await renderColourWidgetCard(data['widget_hi']!)));
        }
      });
    });

    test('is first in the sheet, so it is the one picked', () {
      expect(homeWidgets.map((w) => w.id), ['colour', 'day', 'planets']);
      expect(homeWidgets.first.needsChart, isFalse);
      expect(File(homeWidgets.first.preview).existsSync(), isTrue);
      expect(File(homeWidgets.first.previewFor('hi')).existsSync(), isTrue);
      expect(homeWidgets.first.previewFor('hi'), isNot(homeWidgets.first.previewFor('en')));
    });

    test('is declared to Android', () {
      const res = 'android/app/src/main';
      expect(File('$res/AndroidManifest.xml').readAsStringSync(), contains('android:name=".ColourWidgetProvider"'));
      expect(File('$res/kotlin/com/consumers/astrodaily/MainActivity.kt').readAsStringSync(), contains('"colour" to ColourWidgetProvider::class.java'));
      expect(File('$res/res/xml/colour_widget_info.xml').readAsStringSync(), contains('@layout/colour_widget'));
      for (final lang in ['values', 'values-hi']) {
        final strings = File('$res/res/$lang/strings.xml').readAsStringSync();
        expect(strings, contains('name="colour_widget_name"'));
        expect(strings, contains('name="colour_widget_description"'));
      }
    });

    test('the background refresh draws the days, only for a widget somebody has, and not after sign-out', () async {
      Future<List<List<ColourWidgetData>>> run({required MemoryConfigStore store, bool present = true, int status = 200, bool signOut = false}) async {
        final got = <List<ColourWidgetData>>[];
        await refreshColourWidgetOnce(
          store: store,
          present: () async => present,
          fetch: (t) async {
            if (signOut) store.value = null;
            return status == 200 ? json(fixture) : http.Response('', status);
          },
          draw: (d) async => () async => got.add(d),
          clear: () async {},
        );
        return got;
      }

      final got = await run(store: MemoryConfigStore()..value = config('hi'));
      expect(got.single.length, colourWidgetDays(days, 'hi').length);
      expect(got.single.first.headline, 'पीला पहनें');
      expect(await run(store: MemoryConfigStore()), isEmpty);
      expect(await run(store: MemoryConfigStore()..value = config(), present: false), isEmpty);
      expect(await run(store: MemoryConfigStore()..value = config(), status: 404), isEmpty); // an older server
      expect(await run(store: MemoryConfigStore()..value = config(), signOut: true), isEmpty);
    });

    group('on the phone', () {
      late Directory files;
      setUp(() {
        TestWidgetsFlutterBinding.ensureInitialized();
        files = Directory.systemTemp.createTempSync('colour');
        final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => files.path);
        messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/android_intent'), (_) async => null);
        addTearDown(() {
          files.deleteSync(recursive: true);
          messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
          messenger.setMockMethodCallHandler(const MethodChannel('dev.fluttercommunity.plus/android_intent'), null);
        });
      });

      List<String> names() => [for (final f in files.listSync()) f.path.split('/').last]..sort();
      final png = Uint8List.fromList([1]);

      test('pictures by date and time: old ones go, a new owner and sign-out remove them', () async {
        await WidgetStore.claimColour('me|en');
        await WidgetStore.saveColour({'2026-12-31_0000': png, '2027-01-01_0000': png});
        File('${files.path}/colour_widget_2026-12-30_0000.png.part').writeAsBytesSync(png); // left by a killed save
        await WidgetStore.saveColour({'2027-01-01_0000': png, '2027-01-01_1106': png});
        expect(names(), ['colour_widget.for', 'colour_widget_2027-01-01_0000.png', 'colour_widget_2027-01-01_1106.png']);
        await WidgetStore.claimColour('me|en');
        expect(names(), hasLength(3));
        await WidgetStore.claimColour('me|hi');
        expect(names(), ['colour_widget.for']);
        await WidgetStore.saveColour({'2027-01-01_0000': png});
        File('${files.path}/colour_widget_2027-01-02_0000.png.part').writeAsBytesSync(png);
        File('${files.path}/colour_widget.present').writeAsStringSync('1');
        await WidgetStore.clear();
        expect(names(), ['colour_widget.present']); // the widget is still on the home screen
      });
    });
  });

  group('a sign-out while pictures are being made leaves none behind', () {
    late Directory files;
    final png = Uint8List.fromList([1, 2, 3]);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channels = ['plugins.flutter.io/path_provider', 'dev.fluttercommunity.plus/android_intent'];
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      files = Directory.systemTemp.createTempSync('widgets');
      messenger.setMockMethodCallHandler(MethodChannel(channels[0]), (_) async => files.path);
      messenger.setMockMethodCallHandler(MethodChannel(channels[1]), (_) async => null);
    });
    tearDown(() {
      files.deleteSync(recursive: true);
      for (final c in channels) {
        messenger.setMockMethodCallHandler(MethodChannel(c), null);
      }
    });
    List<String> pictures() => [for (final f in files.listSync()) f.path.split('/').last]..retainWhere((n) => n.contains('.png'));

    final planets = File('test/fixtures/planets.json').readAsStringSync();
    final dayCard = {'date': '2026-12-31', 'score': 4, 'best_window': {'label': 'x', 'start': '2026-12-31T16:16:00', 'end': '2026-12-31T17:34:00'}};

    // The three background draws; [during] is what happens while each is drawing, [after] while it is being saved.
    Future<void> refresh(MemoryConfigStore store, {void Function()? during, void Function()? after}) async {
      SaveWidget saving(Future<void> Function() save) => () async {
            await save();
            after?.call();
          };
      final config = store.value;
      await refreshWidgetOnce(
        store: store,
        fetch: (t, l) async => json(dayCard),
        draw: (d) async {
          during?.call();
          return saving(() => WidgetStore.save({'0000': png, '1734': png}, d.isoDate));
        },
        clearWidget: WidgetStore.clear,
      );
      store.value = config;
      await refreshPlanetWidgetOnce(
        store: store,
        present: () async => true,
        fetch: (t, l) async => http.Response.bytes(utf8.encode(planets), 200),
        draw: (c, iso) async {
          during?.call();
          return saving(() => WidgetStore.savePlanets([for (var i = 0; i < 5; i++) png], iso));
        },
        clear: WidgetStore.clearPlanets,
      );
      store.value = config;
      await refreshColourWidgetOnce(
        store: store,
        present: () async => true,
        fetch: (t) async => json(fixture),
        draw: (d) async {
          during?.call();
          return saving(() => WidgetStore.saveColour({'2026-12-31_0000': png}));
        },
        clear: WidgetStore.clearColour,
      );
    }

    test('in the background', () async {
      final store = MemoryConfigStore()..value = config();
      await refresh(store);
      expect(pictures(), hasLength(8)); // with nobody signing out, all are saved
      await WidgetStore.clear();
      await refresh(store, during: () => store.value = null);
      expect(pictures(), isEmpty);
      await refresh(store, after: () => store.value = null);
      expect(pictures(), isEmpty);
      await refresh(store, during: () => store.value = WidgetConfig(token: 'someone else', lang: 'en', issuedAt: DateTime.now().toUtc()));
      expect(pictures(), isEmpty);
    });

    testWidgets('in the app', (tester) async {
      await tester.runAsync(() async {
        await loadFonts();
        await initializeDateFormatting();
        final bridge = AndroidWidgetBridge(background: WidgetBackground(store: MemoryConfigStore()));
        final data = widgetCardDataFromServer(dayCard, 'en', now: DateTime(2026, 12, 31, 6));
        final drawing = bridge.update(data);
        await bridge.stop();
        await drawing;
        final answer = Completer<List<DailyDay>>();
        final colour = bridge.updateColour(owner: 'me', lang: 'en', fetch: () => answer.future);
        await bridge.stop();
        answer.complete(days);
        expect(await colour, isFalse);
        expect(pictures(), isEmpty);
      });
    });

    testWidgets('a newer request that fails keeps the older one; a newer one that works, or another owner, does not', (tester) async {
      await tester.runAsync(() async {
        await loadFonts();
        await initializeDateFormatting();
        final bridge = AndroidWidgetBridge(background: WidgetBackground(store: MemoryConfigStore()));
        (Completer<List<DailyDay>>, Future<bool>) ask(String owner) {
          final c = Completer<List<DailyDay>>()..future.ignore(); // it may fail before it is asked for
          return (c, bridge.updateColour(owner: owner, lang: 'en', fetch: () => c.future));
        }

        final one = days.sublist(0, 1), two = days.sublist(1, 2);
        var (older, olderDone) = ask('me');
        var (newer, newerDone) = ask('me');
        newer.completeError(StateError('offline'));
        expect(await newerDone, isFalse);
        older.complete(one);
        expect(await olderDone, isTrue);
        expect(pictures(), everyElement(startsWith('colour_widget_2026-12-31')));
        expect(pictures(), isNotEmpty);

        (older, olderDone) = ask('me');
        (newer, newerDone) = ask('me');
        newer.complete(two);
        expect(await newerDone, isTrue);
        older.complete(one);
        expect(await olderDone, isFalse);
        expect(pictures(), everyElement(startsWith('colour_widget_2027-01-01')));

        (older, olderDone) = ask('me');
        (newer, newerDone) = ask('someone else');
        newer.completeError(StateError('offline'));
        older.complete(one);
        expect((await olderDone, await newerDone), (false, false));
        expect(pictures(), isEmpty);
      });
    });

    test('the "your day" widget keeps a picture for each part of the day, and clears them all', () async {
      await WidgetStore.save({'0000': png, '0831': png, '1734': png}, '2026-12-31');
      expect(pictures()..sort(), ['day_widget.png', 'day_widget_0831.png', 'day_widget_1734.png']);
      await WidgetStore.save({'0000': png, '1106': png}, '2027-01-01');
      expect(pictures()..sort(), ['day_widget.png', 'day_widget_1106.png']);
      await WidgetStore.clear();
      expect(pictures(), isEmpty);
    });
  });

  testWidgets('a calendar day names the same good time as "Best time today"', (tester) async {
    final j = jsonDecode(File('test/fixtures/rashi_card.json').readAsStringSync()) as Map<String, dynamic>;
    final label = (j['windows']['best'] as List).first['label'];
    j['windows']['best'] = [
      {'label': label, 'start': '${j['date']}T16:16:00', 'end': '${j['date']}T17:34:00'},
      {'label': label, 'start': '${j['date']}T07:13:00', 'end': '${j['date']}T08:31:00'},
    ];
    final day = DayCard.fromJson(j);
    final date = DateTime.parse(day.date);
    for (final (now, shown) in [
      (date.add(const Duration(hours: 6)), '07:13'),
      (date.add(const Duration(hours: 10)), '16:16'),
      (date.add(const Duration(hours: 20)), null),
      (date.subtract(const Duration(days: 3)), '07:13'),
      (date.add(const Duration(days: 3)), '07:13'),
    ]) {
      screen(tester);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [nowProvider.overrideWithValue(() => now), sharedPreferencesProvider.overrideWithValue(await SharedPreferences.getInstance())],
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DayCardBody(card: day, lang: 'en', cityLabel: 'Delhi', showHoroscopeText: false)))),
      ));
      final tiles = tester.widgetList<TimeTile>(find.byType(TimeTile)).where((t) => t.caption == Strings('en').goodTime);
      expect(tiles.map((t) => t.window.start), [?shown], reason: '$now');
    }
  });

  group('one best time everywhere', () {
    List<TimeWindow> windowsOf(DailyDay d) => [for (final c in d.cards) if (c.window != null) c.window!];

    test('the "For today" row, both widgets and "Best time today" agree at every time of the day', () {
      for (final day in days) {
        final date = DateTime.parse(day.date);
        // In the server's order for "Best time today": best ranked first, which is not always the earliest.
        final best = windowsOf(day).reversed.toList();
        final card = {
          'date': day.date,
          'score': 3,
          'best_window': {'label': 'x', 'start': '${day.date}T${best.first.start}:00', 'end': '${day.date}T${best.first.end}:00'},
          'best_windows': [for (final w in best) {'label': 'x', 'start': '${day.date}T${w.start}:00', 'end': '${day.date}T${w.end}:00'}],
        };
        final pictures = colourWidgetDays([day], 'en');
        for (var minute = 0; minute < 24 * 60; minute += 7) {
          final now = date.add(Duration(minutes: minute));
          final expected = nextWindow([for (final w in best) DayWindow(w, date)], now)?.window.range; // BestTimeCard's line
          final row = cardsAt(day.cards, date, now).where((c) => c.kind == 'good_time').firstOrNull?.window?.range;
          final hhmm = '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
          final colour = pictures.lastWhere((p) => p.from.compareTo(hhmm) <= 0).cells.where((c) => c.kind == 'good_time').firstOrNull?.value;
          final yourDay = widgetCardDataFromServer(card, 'en', now: now).goodRange;
          // The "your day" picture on show then, drawn hours earlier.
          final drawn = dayWidgetPictures(widgetCardDataFromServer(card, 'en', now: date));
          final later = drawn[drawn.keys.lastWhere((from) => from.compareTo(hhmm) <= 0)]!.goodRange;
          expect((row, colour, yourDay, later), (expected, expected, expected, expected), reason: '${day.date} $hhmm');
        }
      }
    });

    test('an older server sends only one window to the widget', () {
      final j = {'date': '2026-12-31', 'score': 3, 'best_window': {'label': 'x', 'start': '2026-12-31T16:16:00', 'end': '2026-12-31T17:34:00'}};
      expect(widgetCardDataFromServer(j, 'en', now: DateTime(2026, 12, 31, 6)).goodRange, '16:16–17:34');
    });

    for (final (hour, range) in [(6, '07:13 – 08:31'), (10, '16:16 – 17:34'), (20, null)]) {
      testWidgets('on Today at $hour o\'clock', (tester) async {
        final api = DailyApi(cardsJson());
        final j = jsonDecode(File('test/fixtures/rashi_card.json').readAsStringSync()) as Map<String, dynamic>;
        api.best = [for (final w in windowsOf(days[0]).reversed) TimeWindow(label: (j['windows']['best'] as List).first['label'] as String, start: w.start, end: w.end)];
        screen(tester);
        await pumpApp(tester, api: api, prefs: {'rashi': 4, 'push_prompted': true}, now: DateTime(2026, 12, 31, hour));
        await toRow(tester);
        if (range == null) {
          expect(k('daily-good_time'), findsNothing);
        } else {
          expect(find.descendant(of: k('daily-good_time'), matching: find.text('Good time ${range.replaceAll(' ', '')}')), findsOneWidget);
        }
        await tester.scrollUntilVisible(k('best-time-card'), 200, scrollable: find.byType(Scrollable).first);
        expect(k('best-time-range'), range == null ? findsNothing : findsOneWidget);
        if (range != null) expect(tester.widget<Text>(k('best-time-range')).data, range);
      });
    }
  });

  group('after a lock or a sign-out, the same day', () {
    Future<(DailyApi, FakeWidgetBridge)> open(WidgetTester tester) async {
      final api = DailyApi(cardsJson())..days = days;
      api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune', moonSign: 4));
      final user = AppUser.fromJson({...readyUser.toJson(), 'hard_paywall': true, 'locked': false});
      api
        ..account = user
        ..loginResult = user;
      final bridge = FakeWidgetBridge()
        ..colourWidget = true
        ..planetWidget = true;
      await pumpAuthApp(tester, api: api, prefs: {'push_prompted': true}, store: MemoryTokenStore()..value = savedSession(user), overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      return (api, bridge);
    }

    Future<void> pumps(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('locked by the paywall, then unlocked: both widgets are filled again', (tester) async {
      final (api, bridge) = await open(tester);
      expect((bridge.colourUpdates.length, bridge.planetUpdates.length), (1, 1));
      Future<void> back(bool locked) async {
        api.account = api.account!.withAccess(hardPaywall: true, locked: locked);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await pumps(tester);
      }

      expect(bridge.shown, isTrue);
      await back(true);
      expect((bridge.stopped, bridge.shown), (1, false));
      expect((bridge.colourUpdates.length, bridge.planetUpdates.length), (1, 1)); // nothing drawn while locked
      await back(false);
      expect((bridge.colourUpdates.length, bridge.planetUpdates.length), (2, 2));
    });

    testWidgets('signed out, then the same person signs in: both widgets are filled again', (tester) async {
      final (_, bridge) = await open(tester);
      final auth = containerOf(tester).read(authProvider.notifier);
      expect(bridge.shown, isTrue);
      final leaving = auth.signOut();
      expect((bridge.stopped, bridge.shown), (1, false)); // emptied at once, before the server has been asked anything
      await leaving;
      await pumps(tester);
      expect(bridge.stopped, greaterThanOrEqualTo(1)); // cleared at once, and again when the account is gone
      expect((bridge.colourUpdates.length, bridge.planetUpdates.length), (1, 1));
      await auth.signIn();
      await pumps(tester);
      expect((bridge.colourUpdates.length, bridge.planetUpdates.length), (2, 2));
    });
  });

  group('the app keeps the widget up to date', () {
    Future<(DailyApi, FakeWidgetBridge)> open(WidgetTester tester, {required bool placed, Object? cards = const Object(), String lang = 'en'}) async {
      screen(tester);
      final api = DailyApi(cards == null ? null : cardsJson())..days = days;
      api.profiles.add(const BirthProfile(id: 'p1', label: 'Me', birthDate: '1996-08-14', birthTime: '07:45', placeName: 'Pune', moonSign: 4));
      final bridge = FakeWidgetBridge()..colourWidget = placed;
      await pumpApp(tester, api: api, prefs: {'lang': lang, 'push_prompted': true}, overrides: [widgetBridgeProvider.overrideWithValue(bridge)]);
      return (api, bridge);
    }

    testWidgets('once for the day, again in another language', (tester) async {
      final (api, bridge) = await open(tester, placed: true);
      expect(bridge.colourUpdates, hasLength(1));
      expect(bridge.colourUpdates.single.$3, 'en');
      await containerOf(tester).read(settingsProvider.notifier).setLang('hi');
      await tester.pumpAndSettle();
      expect(bridge.colourUpdates, hasLength(2));
      expect(bridge.colourUpdates.last.$3, 'hi');
      expect(bridge.colourUpdates.last.$2, isNot(bridge.colourUpdates.first.$2)); // so the old pictures are removed
    });

    testWidgets('nothing is asked for without the widget', (tester) async {
      final (api, bridge) = await open(tester, placed: false);
      expect(api.dayRequests, isEmpty);
      expect(bridge.colourUpdates, isEmpty);
    });

    testWidgets('an older server is not asked', (tester) async {
      final (api, _) = await open(tester, placed: true, cards: null);
      expect(api.dayRequests, isEmpty);
    });
  });
}
