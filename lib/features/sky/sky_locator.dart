import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import 'solar_model.dart';

/// Approximate, in-use location for "Where to look". Null means unavailable or denied; callers fall back to a city.
abstract class SkyLocator {
  Future<SolarLocation?> coarse();
}

class GeolocatorSkyLocator implements SkyLocator {
  @override
  Future<SolarLocation?> coarse() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return SolarLocation(name: '', latitude: position.latitude, longitude: position.longitude);
    } catch (_) {
      return null;
    }
  }
}

final skyLocatorProvider = Provider<SkyLocator>((_) => GeolocatorSkyLocator());
