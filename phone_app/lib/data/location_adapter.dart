import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationAdapter {
  Future<Position> locate() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Location services are off. Choose an area manually.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError(
        'Location access is unavailable. Choose an area manually.',
      );
    }

    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } on TimeoutException {
      if (!kIsWeb) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;
      }
      throw StateError(
        'Could not detect your GPS location in time. Choose an area manually.',
      );
    } catch (_) {
      if (!kIsWeb) {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;
      }
      rethrow;
    }
  }
}
