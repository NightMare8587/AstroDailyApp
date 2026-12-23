import 'package:astrodaily/core/sound/noise.dart';
import 'package:astrodaily/core/api/sounds.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('each noise is a valid, loopable WAV and the kinds differ', () {
    final wav = [for (final k in NoiseKind.values) makeNoiseWav(k)];
    for (final w in wav) {
      expect(String.fromCharCodes(w.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(w.sublist(8, 12)), 'WAVE');
      expect(w.length, 44 + (noiseRate * 11) * 2);
    }
    expect(wav[0].sublist(1000, 1100), isNot(wav[2].sublist(1000, 1100)));
  });

  testWidgets('a scene opens its player, plays its noise, counts down and the timer stops it', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final player = soundLog;
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);
    expect(find.text('Calm'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('scene-sleep')));
    await tester.pumpAndSettle();
    expect(player.log, ['play brown']);
    expect(find.byKey(const ValueKey('countdown')), findsNothing); // sleep timer starts off
    await tester.tap(find.byKey(const ValueKey('timer-15')));
    await tester.pump();
    expect(find.text('15:00'), findsOneWidget);
    await tester.pump(const Duration(minutes: 15));
    expect(player.log.last, 'stop');

    await tester.tap(find.byKey(const ValueKey('player-toggle')));
    await tester.pump();
    expect(player.log.last, 'play brown');
    await tester.tap(find.byKey(const ValueKey('player-toggle')));
    await tester.pump();
    expect(player.log.last, 'stop');
    await tester.tap(find.byKey(const ValueKey('player-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('scene-focus')), findsOneWidget);
  });

  testWidgets('closing the player stops the sound', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    final player = soundLog;
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene-sleep')));
    await tester.pumpAndSettle();
    expect(player.log, ['play brown']);
    await tester.tap(find.byKey(const ValueKey('player-close')));
    await tester.pumpAndSettle();
    expect(player.log.last, 'stop');
  });

  testWidgets('Focus plays its smooth air sound on a 25 minute timer', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene-focus')));
    await tester.pumpAndSettle();
    expect(soundLog.log, ['play focus']);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('timer-off')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('player-toggle'))); // stop, so no timer is left pending
    await tester.pump();
  });

  testWidgets('library sounds are cards on the home: a free one opens its player, a locked one shows a lock and opens Premium', (tester) async {
    final api = FakeApi()
      ..soundTracks = const [
        SoundTrack(id: 1, scene: 'calm', art: 'rain', titleEn: 'Rain', titleHi: 'बारिश', premium: false, locked: false, url: 'https://a.example/rain.mp3', credit: 'Rain by Sam (CC BY 4.0)'),
        SoundTrack(id: 2, scene: 'calm', art: 'ocean', titleEn: 'Ocean', titleHi: 'सागर', premium: true, locked: true),
      ];
    await pumpApp(tester, prefs: {'rashi': 4}, api: api);
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('track-2')), 300);
    expect(find.text('Rain'), findsOneWidget);
    expect(find.text('Ocean'), findsOneWidget);
    expect(find.byKey(const ValueKey('card-lock')), findsOneWidget); // only the Premium one

    await tester.tap(find.byKey(const ValueKey('track-2'))); // locked: Premium page, nothing plays
    await tester.pumpAndSettle();
    expect(soundLog.log, isEmpty);
    expect(find.byKey(const ValueKey('paywall-title')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('paywall-close')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.byKey(const ValueKey('track-1')), 300);
    await tester.tap(find.byKey(const ValueKey('track-1')));
    await tester.pumpAndSettle();
    expect(soundLog.log, ['play track:1']);
    expect(find.text('RAIN'), findsOneWidget);
    expect(find.text('Rain by Sam (CC BY 4.0)'), findsOneWidget);
    expect(find.byKey(const ValueKey('timer-off')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('player-toggle'))); // stop, so no timer is left pending
    await tester.pump();
    expect(soundLog.log.last, 'stop');
  });
}
