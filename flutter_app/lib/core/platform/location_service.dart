import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// One reading from the device's location provider, unchanged.
class GpsReading {
  const GpsReading({required this.latitude, required this.longitude, required this.accuracy, required this.timestamp});

  final double latitude;
  final double longitude;

  /// Accuracy reported by the device for exactly this reading, in metres.
  final double accuracy;
  final DateTime timestamp;

  factory GpsReading.fromPosition(Position p) => GpsReading(latitude: p.latitude, longitude: p.longitude, accuracy: p.accuracy, timestamp: p.timestamp);
}

/// Why no location could be obtained, with the same wording as the React app.
class LocationFailure implements Exception {
  const LocationFailure(this.message);
  final String message;
}

/// Device location (browser Geolocation API on the web, GPS/fused location on phones), always
/// with the user's permission, high accuracy and no cached position.
class LocationService {
  const LocationService();

  /// Makes sure location services are on and permission is granted; throws [LocationFailure].
  Future<void> ensurePermission() async {
    if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure('Location services are turned off. Turn on location (GPS) in your device settings and try again, or use gallery upload.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw LocationFailure(
        kIsWeb
            ? 'Location permission was denied. A live camera report needs your device location: allow location for this site in your browser settings and try again, or use gallery upload.'
            : 'Location permission was denied. A live camera report needs your device location: allow location for this app in your device settings and try again, or use gallery upload.',
      );
    }
  }

  LocationSettings _settings({Duration? timeLimit}) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      // Fresh readings only; the fused provider reports coarse fixes first and improves them.
      return AndroidSettings(accuracy: LocationAccuracy.best, distanceFilter: 0, timeLimit: timeLimit);
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(accuracy: LocationAccuracy.best, distanceFilter: 0, timeLimit: timeLimit, pauseLocationUpdatesAutomatically: false);
    }
    // Web: enableHighAccuracy, maximumAge 0 (never a cached position).
    return WebSettings(accuracy: LocationAccuracy.best, maximumAge: Duration.zero, timeLimit: timeLimit);
  }

  /// A fresh high-accuracy watch. Errors are mapped to [LocationFailure].
  Stream<GpsReading> watch() =>
      Geolocator.getPositionStream(locationSettings: _settings()).map(GpsReading.fromPosition).handleError((Object error) => throw _failure(error));

  /// One fresh reading (used by "Go to my location" on the map).
  Future<GpsReading> current() async {
    await ensurePermission();
    try {
      final p = await Geolocator.getCurrentPosition(locationSettings: _settings(timeLimit: const Duration(seconds: 15)));
      return GpsReading.fromPosition(p);
    } catch (error) {
      throw _failure(error);
    }
  }

  LocationFailure _failure(Object error) {
    if (error is LocationFailure) return error;
    if (error is PermissionDeniedException) {
      return const LocationFailure(
        'Location permission was denied. A live camera report needs your device location: allow location and try again, or use gallery upload.',
      );
    }
    if (error is TimeoutException) {
      return const LocationFailure('Finding your location is taking too long. Check that location services are on and try again, or use gallery upload.');
    }
    if (error is LocationServiceDisabledException) {
      return const LocationFailure(
        'Your device could not determine its location. Check that location services are turned on, move to an open area, and try again — or use gallery upload.',
      );
    }
    return const LocationFailure('Your location could not be determined. Try again or use gallery upload.');
  }
}

/// Readings older than this are not used for the photo (the citizen may have moved).
const gpsMaxReadingAge = Duration(seconds: 30);

/// The most precise reading from the last [gpsMaxReadingAge] (falls back to the newest).
/// Always a real, unmodified reading (React LiveCameraCapture.bestRecentReading).
GpsReading? bestRecentReading(List<GpsReading> readings) {
  if (readings.isEmpty) return null;
  final newest = readings.last;
  var best = newest;
  for (final r in readings) {
    if (newest.timestamp.difference(r.timestamp) <= gpsMaxReadingAge && r.accuracy < best.accuracy) best = r;
  }
  return best;
}
