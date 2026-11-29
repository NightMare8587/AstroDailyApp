import 'dart:math';
import 'dart:typed_data';

enum NoiseKind { white, pink, brown }

const noiseRate = 22050;
const _seconds = 12;
const _fade = noiseRate; // one second of overlap, so the loop has no click

/// A looping WAV (16-bit, mono) of the given noise, made here so the app needs no audio files.
Uint8List makeNoiseWav(NoiseKind kind) {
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
