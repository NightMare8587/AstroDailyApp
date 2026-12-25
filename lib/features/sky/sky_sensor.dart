import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Live phone pointing direction for the sky finder, sent across the WebView bridge when browser events give nothing.
class SkyOrientation {
  const SkyOrientation({
    required this.available,
    required this.azimuth,
    required this.altitude,
    this.lowAccuracy = false,
  });

  const SkyOrientation.unavailable() : this(available: false, azimuth: 0, altitude: 0, lowAccuracy: false);

  final bool available;
  final double azimuth; // degrees clockwise from North [0, 360)
  final double altitude; // degrees above horizon [-90, 90]
  final bool lowAccuracy;

  Map<String, Object?> toJson() => {
    'available': available,
    'az': double.parse(azimuth.toStringAsFixed(2)),
    'alt': double.parse(altitude.toStringAsFixed(2)),
    'lowAccuracy': lowAccuracy,
  };
}

/// Computes tilt-compensated compass azimuth and altitude for the back of the phone (-Z axis in device coordinates)
/// from accelerometer [ax, ay, az] and magnetometer [mx, my, mz] readings. Returns null if the vectors are degenerate
/// (for instance in free fall or when magnetic field is parallel to gravity).
SkyOrientation? computeSkyOrientation({
  required double ax,
  required double ay,
  required double az,
  required double mx,
  required double my,
  required double mz,
  double? fallbackAzimuth,
}) {
  final aNorm = math.sqrt(ax * ax + ay * ay + az * az);
  final mNorm = math.sqrt(mx * mx + my * my + mz * mz);
  if (aNorm < 1.0 || mNorm < 1e-3) return null;

  // Unit Up vector in device coordinates.
  final ux = ax / aNorm;
  final uy = ay / aNorm;
  final uz = az / aNorm;

  // East = M x U in device coordinates.
  final exRaw = my * uz - mz * uy;
  final eyRaw = mz * ux - mx * uz;
  final ezRaw = mx * uy - my * ux;
  final eNorm = math.sqrt(exRaw * exRaw + eyRaw * eyRaw + ezRaw * ezRaw);
  if (eNorm < 1e-3) return null;
  final ez = ezRaw / eNorm;
  final ex = exRaw / eNorm;
  final ey = eyRaw / eNorm;

  // North = U x E in device coordinates.
  final nz = ux * ey - uy * ex;

  // Look vector is the back of the phone (0, 0, -1), so its (East, North, Up) components are (-ez, -nz, -uz).
  final lookEast = -ez;
  final lookNorth = -nz;
  final lookUp = (-uz).clamp(-1.0, 1.0);
  final altitude = math.asin(lookUp) * 180 / math.pi;

  final horiz = math.sqrt(lookEast * lookEast + lookNorth * lookNorth);
  final double azimuth;
  if (horiz < 0.08 && fallbackAzimuth != null) {
    azimuth = fallbackAzimuth;
  } else {
    azimuth = (math.atan2(lookEast, lookNorth) * 180 / math.pi + 360) % 360;
  }

  // Earth's surface magnetic field is roughly 25..65 uT; values outside 18..75 uT suggest magnetic interference.
  final lowAccuracy = mNorm < 18.0 || mNorm > 75.0;
  return SkyOrientation(available: true, azimuth: azimuth, altitude: altitude, lowAccuracy: lowAccuracy);
}

abstract class SkySensor {
  Stream<SkyOrientation> watch();
}

class SensorsPlusSkySensor implements SkySensor {
  static const _period = Duration(milliseconds: 33);
  static const _noDataTimeout = Duration(milliseconds: 1600);
  static const _smooth = 0.28;

  @override
  Stream<SkyOrientation> watch() {
    late final StreamController<SkyOrientation> controller;
    StreamSubscription<AccelerometerEvent>? accSub;
    StreamSubscription<MagnetometerEvent>? magSub;
    Timer? watchdog;

    double? sx, sy, sz;
    double? mx, my, mz;
    double? lastAz;
    var emitted = false;
    var closed = false;

    void reportUnavailable() {
      if (closed || emitted) return;
      emitted = true;
      controller.add(const SkyOrientation.unavailable());
    }

    void maybeEmit() {
      if (closed || sx == null || mx == null) return;
      final reading = computeSkyOrientation(
        ax: sx!,
        ay: sy!,
        az: sz!,
        mx: mx!,
        my: my!,
        mz: mz!,
        fallbackAzimuth: lastAz,
      );
      if (reading == null) return;
      emitted = true;
      watchdog?.cancel();
      watchdog = null;
      lastAz = reading.azimuth;
      controller.add(reading);
    }

    void start() {
      watchdog = Timer(_noDataTimeout, reportUnavailable);
      try {
        accSub = accelerometerEventStream(samplingPeriod: _period).listen(
          (e) {
            if (sx == null) {
              sx = e.x;
              sy = e.y;
              sz = e.z;
            } else {
              sx = sx! + (e.x - sx!) * _smooth;
              sy = sy! + (e.y - sy!) * _smooth;
              sz = sz! + (e.z - sz!) * _smooth;
            }
            maybeEmit();
          },
          onError: (_) => reportUnavailable(),
        );
        magSub = magnetometerEventStream(samplingPeriod: _period).listen(
          (e) {
            if (mx == null) {
              mx = e.x;
              my = e.y;
              mz = e.z;
            } else {
              mx = mx! + (e.x - mx!) * _smooth;
              my = my! + (e.y - my!) * _smooth;
              mz = mz! + (e.z - mz!) * _smooth;
            }
            maybeEmit();
          },
          onError: (_) => reportUnavailable(),
        );
      } catch (_) {
        reportUnavailable();
      }
    }

    void stop() {
      closed = true;
      watchdog?.cancel();
      watchdog = null;
      unawaited(accSub?.cancel());
      unawaited(magSub?.cancel());
      accSub = null;
      magSub = null;
    }

    controller = StreamController<SkyOrientation>(onListen: start, onCancel: stop);
    return controller.stream;
  }
}

final skySensorProvider = Provider<SkySensor>((_) => SensorsPlusSkySensor());
