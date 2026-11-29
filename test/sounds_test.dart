import 'package:astrodaily/core/sound/noise.dart';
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

  testWidgets('Focus plays pink noise on a 25 minute timer', (tester) async {
    await pumpApp(tester, prefs: {'rashi': 4});
    await tester.tap(find.byKey(const ValueKey('tab-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('scene-focus')));
    await tester.pumpAndSettle();
    expect(soundLog.log, ['play pink']);
    expect(find.text('25:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('timer-off')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('player-toggle'))); // stop, so no timer is left pending
    await tester.pump();
  });
}
