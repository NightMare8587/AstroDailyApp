import 'dart:async';
import 'dart:io';

import 'package:astrodaily/core/api/billing.dart';
import 'package:astrodaily/core/api/models.dart';
import 'package:astrodaily/core/auth/token_store.dart';
import 'package:astrodaily/core/billing/clip_cache.dart';
import 'package:astrodaily/core/state/billing.dart';
import 'package:astrodaily/features/decision/paywall_button.dart';
import 'package:astrodaily/features/premium/offer_paywall_page.dart';
import 'package:astrodaily/core/sound/sounds.dart';
import 'package:astrodaily/core/sound/noise.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'google_paywall_test.dart' show FakeGoogleStore;
import 'helpers.dart';

class _Player extends VideoPlayerPlatform {
  late final events = StreamController<VideoEvent>.broadcast();
  final urls = <String?>[];
  bool never = false; // the network never answers
  bool fails = false;
  bool playing = false, looping = false, disposed = false;
  double volume = -1;
  Duration position = Duration.zero;

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    urls.add(options.dataSource.uri);
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) async* {
    if (fails) throw PlatformException(code: 'VideoError', message: 'no video');
    if (!never) yield VideoEvent(eventType: VideoEventType.initialized, duration: const Duration(seconds: 20), size: const Size(720, 900));
    yield* events.stream;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async => this.looping = looping;
  @override
  Future<void> play(int playerId) async => playing = true;
  @override
  Future<void> pause(int playerId) async => playing = false;
  @override
  Future<void> setVolume(int playerId, double volume) async => this.volume = volume;
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async => this.position = position;
  @override
  Future<Duration> getPosition(int playerId) async => position;
  @override
  Future<void> dispose(int playerId) async => disposed = true;
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
  @override
  Future<void> setAllowBackgroundPlayback(bool allowBackgroundPlayback) async {}
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
}

/// The phone's copy of the clip, without touching the disk.
class _Cache extends ClipCache {
  File? file;
  final saves = <Uri>[];
  final removed = <Uri>[];
  @override
  Future<File?> saved(Uri url) async => file;
  @override
  Future<void> save(Uri url) async => saves.add(url);
  @override
  Future<void> remove(Uri url) async => removed.add(url);
}

/// Google Play with its payment sheet open until [close].
class _OpenSheet extends FakeGoogleStore {
  late final close = Completer<String?>(); // made inside the test, so its clock runs it
  var opened = 0;
  @override
  Future<String?> purchase(Plan plan, {required bool trial, required Future<bool> Function() confirm}) {
    opened++;
    return close.future;
  }
}

void main() {
  final clip = PaywallClip(url: Uri.parse('https://api.test/v1/media/a.mp4'), captions: const [(from: 1, to: 3, text: 'पहली पंक्ति')]);
  setUpAll(() async {
    // The app's own fonts: the test font is far wider, and what fits is the point here.
    for (final family in ['Manrope', 'NotoSansDevanagari']) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
        loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
      }
      await loader.load();
    }
  });
  late _Player player;
  late _OpenSheet store;
  setUp(() {
    VideoPlayerPlatform.instance = player = _Player();
    store = _OpenSheet()..trialDays = const {'monthly': 3};
  });

  List<String> videoEvents() => analyticsLog.events.where((e) => e.startsWith('paywall_video')).toList();
  Finder k(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, {required PaywallClip? clip, String lang = 'en', ClipCache? cache}) async {
    final u = AppUser.fromJson({...readyUser.toJson(), 'language': lang, 'hard_paywall': true, 'locked': true});
    await pumpAuthApp(
      tester,
      api: FakeApi()
        ..account = u
        ..plansResult = Plans(
          provider: 'google',
          clip: clip,
          plans: const [Plan(id: 'monthly', periodDays: 30, priceInr: 49, trialDays: 7), Plan(id: 'yearly', periodDays: 365, priceInr: 399, trialDays: 7)],
        )
        ..sub = const Subscription(premium: false, provider: 'google')
        ..decisionAnswer = sampleAnswer('job'),
      prefs: {'lang': lang},
      store: MemoryTokenStore()..value = savedSession(u),
      overrides: [storeProvider('google').overrideWithValue(store), clipCacheProvider.overrideWithValue(cache)],
    );
    tester.view.padding = const FakeViewPadding(top: 72); // a status bar of 24
    await tapKey(tester, const ValueKey('see-dates'));
    await tester.pumpAndSettle();
  }

  void withoutVideo() {
    expect(k('hard-video'), findsNothing);
    expect(find.text('Your best dates, and ask Dhruv anything'), findsOneWidget);
    expect(find.text('3 days free'), findsOneWidget);
  }

  Future<void> released(WidgetTester tester) async {
    // Cancelling a stream finishes outside the test's clock.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(player.disposed, isTrue);
  }

  Future<void> buys(WidgetTester tester) async {
    await tester.ensureVisible(k('hard-buy'));
    await tester.tap(k('hard-buy'));
    await tester.pump();
    expect(store.opened, 1);
  }

  testWidgets('no address: the paywall as it was, and no player', (tester) async {
    await open(tester, clip: null);
    withoutVideo();
    expect(player.urls, isEmpty);
    await buys(tester);
    store.close.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('plays in a loop with sound, above the offer, with no way to turn it off but the phone', (tester) async {
    await open(tester, clip: clip);
    expect(player.urls, ['https://api.test/v1/media/a.mp4']);
    expect(k('hard-video'), findsOneWidget);
    expect((player.playing, player.looping, player.volume), (true, true, 1));
    expect(find.text('Your best dates, and ask Dhruv anything'), findsNothing);
    final order = ['hard-video', 'hard-headline', 'hard-free', 'hard-then', 'hard-buy'].map((key) => tester.getTopLeft(k(key)).dy).toList();
    expect(order, [...order]..sort());
    // Edge to edge from the very top, under the status bar; the sound button is below that bar.
    final video = tester.getRect(k('hard-video'));
    expect((video.left, video.top, video.right), (0, 0, 360));
    expect(tester.getRect(k('hard-headline')).top - video.bottom, 8);
    expect(find.descendant(of: k('hard-video'), matching: find.byType(IconButton)), findsNothing);
    final account = tester.getRect(k('locked-account'));
    expect((account.left, account.top), (6, 24));
    final button = tester.getRect(k('hard-buy'));
    expect((button.left, button.right, button.height), (16, 344, 54));
  });

  testWidgets('reports start and the end of the first loop once each', (tester) async {
    Future<void> at(int seconds) async {
      player.position = Duration(seconds: seconds);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
    }

    await open(tester, clip: clip);
    expect(videoEvents(), isEmpty); // ready, but nothing has played
    await at(1);
    expect(videoEvents(), ['paywall_video_start {choice: job}']);
    await at(19);
    expect(videoEvents(), hasLength(1));
    await at(0); // round again
    expect(videoEvents().last, 'paywall_video_end {choice: job}');
    await at(19);
    await at(1);
    expect(videoEvents(), ['paywall_video_start {choice: job}', 'paywall_video_end {choice: job}']);
  });

  testWidgets('going back while the store is still answering is reported once it has', (tester) async {
    List<String> closed() => analyticsLog.events.where((e) => e.startsWith('paywall_closed')).toList();
    await open(tester, clip: null);
    await buys(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(closed(), isEmpty);
    store.close.complete(null);
    await tester.pumpAndSettle();
    expect(closed(), ['paywall_closed {source: decision, choice: job}']);
  });

  testWidgets('the clip is fetched while the answer is read, and the saved copy is what plays', (tester) async {
    final cache = _Cache()..file = File('/saved/clip.mp4');
    await open(tester, clip: clip, cache: cache);
    expect(cache.saves, [clip.url]); // asked for by the answer screen
    expect(player.urls.single, startsWith('file:'));
    expect(k('hard-video'), findsOneWidget);
  });

  testWidgets('with no copy yet the clip is streamed, and saved for next time', (tester) async {
    final cache = _Cache();
    await open(tester, clip: clip, cache: cache);
    expect(player.urls, ['https://api.test/v1/media/a.mp4']);
    expect(cache.saves, [clip.url, clip.url]); // the answer screen, then the paywall
    expect(k('hard-video'), findsOneWidget);
  });

  testWidgets('shows the caption of the moment', (tester) async {
    await open(tester, clip: clip);
    expect(k('hard-caption'), findsNothing);
    player.position = const Duration(seconds: 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('पहली पंक्ति'), findsOneWidget);
    player.position = const Duration(seconds: 4);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(k('hard-caption'), findsNothing);
  });

  testWidgets('a clip that cannot load leaves the paywall without it, and it still sells', (tester) async {
    player.fails = true;
    await open(tester, clip: clip);
    withoutVideo();
    expect(videoEvents(), ['paywall_video_failed {choice: job}']);
    await released(tester);
    await buys(tester);
    store.close.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('a clip that breaks while playing goes away too', (tester) async {
    await open(tester, clip: clip);
    player.events.addError(PlatformException(code: 'VideoError', message: 'lost'));
    await tester.pumpAndSettle();
    withoutVideo();
  });

  testWidgets('a network that never answers does not hold up the button', (tester) async {
    player.never = true;
    await open(tester, clip: clip);
    expect(k('hard-video'), findsNothing);
    expect(find.text('3 days free'), findsOneWidget);
    await buys(tester);
    store.close.complete(null);
    await tester.pumpAndSettle();
  });

  testWidgets('stops for the payment sheet, the background and another page; gone after Back', (tester) async {
    await open(tester, clip: clip);
    await buys(tester);
    expect(player.playing, isFalse);
    expect(tester.widget<IconButton>(k('locked-account')).onPressed, isNull); // not while paying
    // The app coming to the front under the sheet does not start it.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(player.playing, isFalse);
    store.close.complete(null);
    await tester.pumpAndSettle();
    expect(player.playing, isTrue);

    Future<void> goes(AppLifecycleState to, {required bool playing}) async {
      tester.binding.handleAppLifecycleStateChanged(to);
      await tester.pump();
      expect(player.playing, playing, reason: '$to');
    }

    // The notification panel, down and up.
    await goes(AppLifecycleState.inactive, playing: true);
    await goes(AppLifecycleState.resumed, playing: true);
    // Out of the app, and back: not before it is really in front.
    await goes(AppLifecycleState.inactive, playing: true);
    await goes(AppLifecycleState.hidden, playing: false);
    await goes(AppLifecycleState.paused, playing: false);
    await goes(AppLifecycleState.hidden, playing: false);
    await goes(AppLifecycleState.inactive, playing: false);
    await goes(AppLifecycleState.resumed, playing: true);

    final nav = Navigator.of(tester.element(k('hard-buy')));
    unawaited(nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())));
    await tester.pumpAndSettle();
    expect(player.playing, isFalse);
    nav.pop();
    await tester.pumpAndSettle();
    expect(player.playing, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(k('hard-buy'), findsNothing);
    await released(tester);
  });

  for (final lang in ['en', 'hi']) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('fits a 320 x 567 phone at $scale times the text size, in $lang: the clip shrinks, the button stays', (tester) async {
        await open(tester, clip: clip, lang: lang);
        tester.view.physicalSize = const Size(960, 1700);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final video = tester.getRect(k('hard-video'));
        expect((video.left, video.top, video.right), (0, 0, 320));
        expect(video.height, greaterThan(110));
        expect(tester.getRect(k('hard-buy')).bottom, lessThan(1700 / 3)); // without scrolling
        expect(tester.state<ScrollableState>(find.byType(Scrollable).last).position.maxScrollExtent, 0);
      });

      testWidgets('without the clip the button stays there too, at $scale times the text size, in $lang', (tester) async {
        await open(tester, clip: null, lang: lang);
        tester.view.physicalSize = const Size(960, 1700);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.getRect(k('hard-buy')).bottom, lessThan(1700 / 3));
        expect(tester.state<ScrollableState>(find.byType(Scrollable).last).position.maxScrollExtent, 0);
      });
    }
  }

  testWidgets('going back is silent at once, while the page is still sliding away', (tester) async {
    await open(tester, clip: clip);
    expect(player.playing, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(player.playing, isFalse);
    await tester.pumpAndSettle();
  });

  group('the one-offer paywall', () {
    Future<void> openOffer(WidgetTester tester, {bool listening = false}) async {
      await pumpApp(
        tester,
        api: FakeApi()
          ..sub = const Subscription(premium: false, provider: 'google')
          ..plansResult = const Plans(provider: 'google', plans: [Plan(id: 'monthly', periodDays: 30, priceInr: 299, trialDays: 3)]),
        prefs: {'rashi': 4},
        overrides: [storeProvider('google').overrideWithValue(store)],
      );
      final context = tester.element(find.byType(Scaffold).first);
      if (listening) {
        await ProviderScope.containerOf(context).read(soundsProvider.notifier).toggle(SoundSource.noise(NoiseKind.brown));
        soundLog.log.clear();
      }
      OfferPaywallPage.open(context, 'first').ignore();
      await tester.pumpAndSettle();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.tap(k('paywall-close'));
      await tester.pumpAndSettle();
    }

    testWidgets('starts with sound every time it opens, with no button to turn it off', (tester) async {
      await openOffer(tester);
      expect((player.playing, player.looping, player.volume), (true, true, 1));
      expect(find.descendant(of: k('paywall-clip'), matching: find.byType(IconButton)), findsNothing);
      await close(tester);
      await released(tester);
      player.volume = -1;
      OfferPaywallPage.open(tester.element(find.byType(Scaffold).first), 'first').ignore();
      await tester.pumpAndSettle();
      expect(player.volume, 1);
    });

    testWidgets('is silent at once on close, and the sound the person had carries on', (tester) async {
      await openOffer(tester, listening: true);
      expect(soundLog.log, ['pause']); // before the video is heard
      expect(player.playing, isTrue);
      await tester.tap(k('paywall-close'));
      await tester.pump();
      expect(player.playing, isFalse); // already while the page slides away
      await tester.pumpAndSettle();
      await released(tester);
      expect(soundLog.log, ['pause', 'resume']);
    });

    testWidgets('leaves alone a phone that was quiet', (tester) async {
      await openOffer(tester);
      await close(tester);
      expect(soundLog.log, isEmpty);
    });

    testWidgets('stops for the Google Play sheet and for the background or a call', (tester) async {
      await openOffer(tester, listening: true);
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
        expect(player.playing, isFalse, reason: '$state');
      }
      for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(player.playing, isTrue);
      await tester.tap(k('buy'));
      await tester.pump();
      expect((store.opened, player.playing), (1, false));
      expect(soundLog.log, ['pause']); // the other sound stays paused while the paywall is up
      store.close.complete(null);
      await tester.pumpAndSettle();
      expect(player.playing, isTrue);
    });

    testWidgets('a clip that cannot load leaves a still picture, and the other sound alone', (tester) async {
      player.fails = true;
      await openOffer(tester, listening: true);
      expect(player.playing, isFalse);
      expect(soundLog.log, isEmpty);
    });

    testWidgets('a clip that breaks while playing goes silent, and the other sound carries on', (tester) async {
      await openOffer(tester, listening: true);
      player.events.addError(PlatformException(code: 'VideoError', message: 'lost'));
      await tester.pumpAndSettle(); // the player that failed is silent by itself
      expect(soundLog.log, ['pause', 'resume']);
      expect(find.byType(VideoPlayer), findsNothing);
    });
  });

  group('the light over the button', () {
    Future<void> show(WidgetTester tester, {VoidCallback? onTap, bool busy = false, bool still = false}) => tester.pumpWidget(ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: still),
              child: Center(child: PaywallButton(label: 'Buy', onTap: onTap, busy: busy)),
            ),
          ),
        ));
    double time(WidgetTester tester) => (tester.widget<CustomPaint>(k('hard-sheen')).painter! as PaywallSheen).time.value;

    testWidgets('crosses every 5 seconds, and stops while busy or greyed out', (tester) async {
      await show(tester, onTap: () {});
      await tester.pump(const Duration(milliseconds: 3600));
      expect(time(tester), closeTo(.72, .001));
      expect(k('hard-sheen'), paints..rect());
      await tester.pump(const Duration(milliseconds: 5000));
      expect(time(tester), closeTo(.72, .001));

      await show(tester, onTap: () {}, busy: true);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 3600));
      expect(time(tester), 0);
      await show(tester);
      expect(tester.widget<Opacity>(find.descendant(of: find.byType(PaywallButton), matching: find.byType(Opacity))).opacity, .45);
      await tester.pump(const Duration(milliseconds: 3600));
      expect(time(tester), 0);
      expect(k('hard-sheen'), paintsNothing);

      await show(tester, onTap: () {});
      await tester.pump(const Duration(milliseconds: 3600));
      expect(time(tester), closeTo(.72, .001));
    });

    testWidgets('never runs when the phone has animations off', (tester) async {
      await show(tester, onTap: () {}, still: true);
      await tester.pumpAndSettle(); // would never settle with the light running
      expect(time(tester), 0);
    });
  });

  group('the clip on the phone', () {
    late Directory dir;
    var fetches = 0;
    var status = 200;
    ClipCache cache() => ClipCache(
          directory: () async => dir,
          client: () => MockClient((_) async {
            fetches++;
            return http.Response.bytes([1, 2, 3], status);
          }),
        );
    setUp(() {
      dir = Directory.systemTemp.createTempSync('clip');
      fetches = 0;
      status = 200;
    });
    tearDown(() => dir.deleteSync(recursive: true));
    final old = Uri.parse('https://api.test/v1/media/a.mp4?v=1');
    final next = Uri.parse('https://api.test/v1/media/a.mp4?v=2');

    test('is downloaded once, and a new address replaces it', () async {
      await cache().save(old);
      await cache().save(old);
      expect(fetches, 1);
      expect(await (await cache().saved(old))!.readAsBytes(), [1, 2, 3]);
      expect(await cache().saved(next), isNull);
      await cache().save(next);
      expect(await cache().saved(next), isNotNull);
      expect(await cache().saved(old), isNull);
    });

    test('keeps nothing when the server does not give the file', () async {
      status = 404;
      await cache().save(old);
      expect(await cache().saved(old), isNull);
    });
  });

  group('what the server sends', () {
    Plans parse(Object? video) => Plans.fromJson({'provider': 'google', 'plans': <dynamic>[], 'paywall_video': ?video}, base: 'https://api.test');

    test('an address on the server itself, and one elsewhere', () {
      final own = parse({'url': '/v1/media/a.mp4', 'captions': [{'from': 1, 'to': 2.5, 'text': 'x'}]}).clip!;
      expect(own.url.toString(), 'https://api.test/v1/media/a.mp4');
      expect(own.captionAt(const Duration(milliseconds: 2400)), 'x');
      expect(own.captionAt(const Duration(milliseconds: 2500)), isNull);
      expect(parse({'url': 'https://cdn.test/b.mp4', 'captions': <dynamic>[]}).clip!.url.host, 'cdn.test');
    });

    test('nothing, or nonsense, is no video and never breaks the plans', () {
      for (final v in [null, 'x', <String, dynamic>{}, {'url': ''}, {'url': '/a.mp4', 'captions': [{'from': 'x'}]}]) {
        expect(parse(v).clip, isNull);
      }
    });
  });
}
