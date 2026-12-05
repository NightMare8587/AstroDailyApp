import 'dart:math';
import 'dart:typed_data';

enum NoiseKind { white, pink, brown, calm, focus }

const noiseRate = 44100;
const _seconds = 12;
const _fade = noiseRate; // one second of overlap, so the loop has no click

// ---- The Calm and Focus scenes: soft, not hissy. Every tone fits a whole number of cycles in the loop (11 s), so the
// ---- loop has no click; the noise parts join through a one-second cross-fade.

double _lowpass(double prev, double x, double fc) => prev + (1 - exp(-2 * pi * fc / noiseRate)) * (x - prev);

/// Brown and pink noise mixed, then low-passed so the sharp high frequencies are gone. Peak 1.
Float64List _softNoise(int seed, double fc, {required double brownMix}) {
  final len = noiseRate * (_seconds - 1);
  final total = len + _fade;
  final rnd = Random(seed);
  final raw = Float64List(total);
  var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0, brown = 0.0, l1 = 0.0, l2 = 0.0;
  for (var i = 0; i < total; i++) {
    final w = rnd.nextDouble() * 2 - 1;
    b0 = 0.99886 * b0 + w * 0.0555179;
    b1 = 0.99332 * b1 + w * 0.0750759;
    b2 = 0.96900 * b2 + w * 0.1538520;
    b3 = 0.86650 * b3 + w * 0.3104856;
    b4 = 0.55000 * b4 + w * 0.5329522;
    b5 = -0.7616 * b5 - w * 0.0168980;
    final pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.11;
    b6 = w * 0.115926;
    brown = (brown + 0.02 * w) / 1.02;
    l1 = _lowpass(l1, pink * (1 - brownMix) + brown * 3.5 * brownMix, fc);
    l2 = _lowpass(l2, l1, fc);
    raw[i] = l2;
  }
  final out = Float64List(len);
  for (var i = 0; i < _fade; i++) {
    final t = i / _fade;
    out[i] = raw[i] * t + raw[len + i] * (1 - t);
  }
  for (var i = _fade; i < len; i++) {
    out[i] = raw[i];
  }
  var peak = 0.0;
  for (final v in out) {
    if (v.abs() > peak) peak = v.abs();
  }
  if (peak > 0) {
    for (var i = 0; i < len; i++) {
      out[i] /= peak;
    }
  }
  return out;
}

/// A warm chord (A2, E3, A3, C#4, E4) whose tones slowly swell and fade out of step with each other.
Float64List _pad() {
  final seconds = _seconds - 1;
  final len = noiseRate * seconds;
  final out = Float64List(len);
  final freqs = [110.0, 164.81, 220.0, 277.18, 329.63].map((f) => (f * seconds).round() / seconds).toList();
  const amps = [1.0, 0.75, 0.6, 0.35, 0.25];
  for (var k = 0; k < freqs.length; k++) {
    for (var i = 0; i < len; i++) {
      final t = i / noiseRate;
      final swell = 0.55 + 0.45 * sin(2 * pi * ((k + 1) * t / seconds + k * 0.23));
      // a slightly detuned twin makes it shimmer gently
      final tone = sin(2 * pi * freqs[k] * t) + 0.5 * sin(2 * pi * (freqs[k] + 1 / seconds) * t + 1.3);
      out[i] += amps[k] * swell * tone;
    }
  }
  var peak = 0.0;
  for (final v in out) {
    if (v.abs() > peak) peak = v.abs();
  }
  for (var i = 0; i < len; i++) {
    out[i] /= peak;
  }
  return out;
}

/// Calm: the pad with a soft breeze underneath.
Float64List _calm() {
  final pad = _pad();
  final bed = _softNoise(21, 420, brownMix: 0.6);
  final out = Float64List(pad.length);
  final seconds = _seconds - 1;
  for (var i = 0; i < pad.length; i++) {
    final t = i / noiseRate;
    final breeze = 0.65 + 0.35 * sin(2 * pi * (t / seconds * 2 + 0.1));
    out[i] = pad[i] * 0.7 + bed[i] * 0.45 * breeze;
  }
  return out;
}

/// Focus: smooth air, like a quiet fan, with a very slow swell.
Float64List _focus() {
  final air = _softNoise(33, 1800, brownMix: 0.35);
  final out = Float64List(air.length);
  final seconds = _seconds - 1;
  for (var i = 0; i < air.length; i++) {
    out[i] = air[i] * (0.9 + 0.1 * sin(2 * pi * (i / noiseRate) / seconds));
  }
  return out;
}

/// The plain noises: white, pink and brown.
Float64List _classic(NoiseKind kind) {
  final total = noiseRate * _seconds;
  final rnd = Random(kind.index + 7);
  final raw = Float64List(total);
  var b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0, brown = 0.0;
  for (var i = 0; i < total; i++) {
    final w = rnd.nextDouble() * 2 - 1;
    switch (kind) {
      case NoiseKind.white:
        raw[i] = w;
      case NoiseKind.pink: // Paul Kellet's filter
        b0 = 0.99886 * b0 + w * 0.0555179;
        b1 = 0.99332 * b1 + w * 0.0750759;
        b2 = 0.96900 * b2 + w * 0.1538520;
        b3 = 0.86650 * b3 + w * 0.3104856;
        b4 = 0.55000 * b4 + w * 0.5329522;
        b5 = -0.7616 * b5 - w * 0.0168980;
        raw[i] = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362;
        b6 = w * 0.115926;
      case NoiseKind.brown:
        brown = (brown + 0.02 * w) / 1.02;
        raw[i] = brown * 3.5;
      case NoiseKind.calm || NoiseKind.focus:
        break; // these two are made by _calm and _focus
    }
  }
  // Join the end to the start with a cross-fade.
  final len = total - _fade;
  final out = Float64List(len);
  for (var i = 0; i < _fade; i++) {
    final t = i / _fade;
    out[i] = raw[i] * t + raw[len + i] * (1 - t);
  }
  for (var i = _fade; i < len; i++) {
    out[i] = raw[i];
  }
  return out;
}

/// A looping WAV (16-bit, mono) of the given sound, made here so the app needs no audio files.
Uint8List makeNoiseWav(NoiseKind kind) {
  final out = switch (kind) {
    NoiseKind.calm => _calm(),
    NoiseKind.focus => _focus(),
    _ => _classic(kind),
  };
  final len = out.length;
  var peak = 0.0;
  for (final v in out) {
    if (v.abs() > peak) peak = v.abs();
  }
  final gain = peak == 0 ? 0.0 : 0.6 / peak;
  final data = ByteData(44 + len * 2);
  void tag(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + len * 2, Endian.little);
  tag(8, 'WAVEfmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, noiseRate, Endian.little);
  data.setUint32(28, noiseRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, len * 2, Endian.little);
  for (var i = 0; i < len; i++) {
    data.setInt16(44 + i * 2, (out[i] * gain * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}
