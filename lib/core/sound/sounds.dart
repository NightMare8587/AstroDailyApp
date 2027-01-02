import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../api/sounds.dart';
import '../analytics/analytics.dart';
import '../i18n/strings.dart';
import '../state/providers.dart';
import 'noise.dart';

/// What can be played: a noise the app makes, or a track from the library.
class SoundSource {
  SoundSource.noise(NoiseKind k)
      : id = 'noise:${k.name}',
        kind = k,
        url = null,
        _track = null;
  SoundSource.track(SoundTrack t)
      : id = 'track:${t.id}',
        kind = null,
        url = t.url,
        _track = t;
  final String id;
  final NoiseKind? kind;
  final String? url;
  final SoundTrack? _track;

  String title(String lang) {
    final track = _track;
    if (track != null) return track.title(lang);
    final s = Strings(lang);
    return switch (kind) {
      NoiseKind.calm => s.sceneCalm,
      NoiseKind.focus => s.sceneFocus,
      NoiseKind.brown => s.sceneSleep,
      NoiseKind.white => s.whiteNoise,
      NoiseKind.pink => s.pinkNoise,
      null => '',
    };
  }
}

/// Plays one looping sound. Swapped for a fake in tests.
abstract class SoundPlayer {
  Future<void> play(SoundSource source);
  Future<void> stop();

  /// True when it was playing and is now paused.
  Future<bool> pause();
  Future<void> resume();
}

class JustAudioSoundPlayer implements SoundPlayer {
  JustAudioSoundPlayer(this._lang);
  final String Function() _lang;
  AudioPlayer? _player;

  @override
  Future<void> play(SoundSource source) async {
    final tag = MediaItem(id: source.id, title: source.title(_lang()));
    final AudioSource audio;
    final kind = source.kind;
    if (kind != null) {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/noise-v2-${kind.name}.wav');
      if (!await file.exists()) await file.writeAsBytes(await compute(makeNoiseWav, kind));
      audio = AudioSource.file(file.path, tag: tag);
    } else {
      audio = AudioSource.uri(Uri.parse(source.url!), tag: tag);
    }
    final p = _player ??= AudioPlayer();
    await p.setAudioSource(audio);
    await p.setLoopMode(LoopMode.one);
    unawaited(p.play());
  }

  @override
  Future<void> stop() async => _player?.stop();

  @override
  Future<bool> pause() async {
    final p = _player;
    if (p == null || !p.playing) return false;
    await p.pause();
    return true;
  }

  @override
  Future<void> resume() async {
    final p = _player;
    if (p != null) unawaited(p.play());
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) => JustAudioSoundPlayer(() => ref.read(settingsProvider).lang));

class SoundsState {
  const SoundsState({this.playing, this.timerMinutes, this.endsAt});
  final String? playing; // a SoundSource id
  final int? timerMinutes; // null = no sleep timer
  final DateTime? endsAt;
}

class SoundsController extends Notifier<SoundsState> {
  Timer? _timer;

  @override
  SoundsState build() {
    ref.onDispose(() => _timer?.cancel());
    return const SoundsState();
  }

  Future<void> toggle(SoundSource source) async {
    if (state.playing == source.id) return stop();
    await ref.read(soundPlayerProvider).play(source);
    ref.read(analyticsProvider).event(AnalyticsEvent.soundPlay, {'sound': source.id, 'kind': source.kind != null ? 'scene' : 'track'});
    state = SoundsState(playing: source.id, timerMinutes: state.timerMinutes);
    _arm();
  }

  Future<void> stop() async {
    _timer?.cancel();
    await ref.read(soundPlayerProvider).stop();
    state = SoundsState(timerMinutes: state.timerMinutes);
  }

  /// Pauses what is playing while something else has the sound (the paywall video). Returns how to carry on
  /// afterwards, or null when nothing was playing.
  Future<Future<void> Function()?> hold() async {
    final id = state.playing;
    if (id == null) return null;
    try {
      final player = ref.read(soundPlayerProvider);
      if (!await player.pause()) return null;
      return () async {
        if (state.playing == id) await player.resume(); // not after the sleep timer has stopped it
      };
    } catch (_) {
      return null;
    }
  }

  /// [minutes] null turns the sleep timer off.
  void setTimer(int? minutes) {
    if (minutes != null && minutes != state.timerMinutes) ref.read(analyticsProvider).event(AnalyticsEvent.soundTimer, {'minutes': minutes});
    state = SoundsState(playing: state.playing, timerMinutes: minutes);
    _arm();
  }

  void _arm() {
    _timer?.cancel();
    final m = state.timerMinutes;
    if (m == null || state.playing == null) return;
    state = SoundsState(playing: state.playing, timerMinutes: m, endsAt: DateTime.now().add(Duration(minutes: m)));
    _timer = Timer(Duration(minutes: m), stop);
  }
}

final soundsProvider = NotifierProvider<SoundsController, SoundsState>(SoundsController.new);

/// The library tracks for this account. An empty list (or a failed call) just means only the noises are offered.
final soundTracksProvider = FutureProvider.autoDispose<List<SoundTrack>>((ref) async {
  try {
    return await ref.watch(apiClientProvider).sounds();
  } catch (_) {
    return const [];
  }
});
