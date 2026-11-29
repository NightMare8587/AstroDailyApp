import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import 'noise.dart';

/// Plays one looping sound. Swapped for a fake in tests.
abstract class SoundPlayer {
  Future<void> play(NoiseKind kind);
  Future<void> stop();
}

class JustAudioSoundPlayer implements SoundPlayer {
  AudioPlayer? _player;

  @override
  Future<void> play(NoiseKind kind) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/noise-${kind.name}.wav');
    if (!await file.exists()) await file.writeAsBytes(await compute(makeNoiseWav, kind));
    final p = _player ??= AudioPlayer();
    await p.setAudioSource(AudioSource.file(file.path, tag: MediaItem(id: kind.name, title: '${kind.name[0].toUpperCase()}${kind.name.substring(1)} noise')));
    await p.setLoopMode(LoopMode.one);
    unawaited(p.play());
  }

  @override
  Future<void> stop() async => _player?.stop();
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) => JustAudioSoundPlayer());

class SoundsState {
  const SoundsState({this.playing, this.timerMinutes, this.endsAt});
  final NoiseKind? playing;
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

  Future<void> toggle(NoiseKind kind) async {
    if (state.playing == kind) return stop();
    await ref.read(soundPlayerProvider).play(kind);
    state = SoundsState(playing: kind, timerMinutes: state.timerMinutes);
    _arm();
  }

  Future<void> stop() async {
    _timer?.cancel();
    await ref.read(soundPlayerProvider).stop();
    state = SoundsState(timerMinutes: state.timerMinutes);
  }

  /// [minutes] null turns the sleep timer off.
  void setTimer(int? minutes) {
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
