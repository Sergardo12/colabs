import 'dart:async';

import 'package:geolocator/geolocator.dart';

class LocationPoint {
  final double lat;
  final double lng;

  const LocationPoint({required this.lat, required this.lng});
}

enum LocationAccessStatus {
  precise,
  approximate,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unavailable,
}

class LocationAccessResult {
  final LocationAccessStatus status;
  final LocationPoint? point;

  const LocationAccessResult({required this.status, this.point});

  bool get hasPoint => point != null;
}

class LocationService {
  Future<LocationPoint?> getCurrentPosition({
    LocationAccuracy accuracy = LocationAccuracy.medium,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(accuracy: accuracy),
      ).timeout(timeout);
      return LocationPoint(lat: position.latitude, lng: position.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<LocationAccessResult> getCurrentLocationForMap({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationAccessResult(
          status: LocationAccessStatus.permissionDenied,
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationAccessResult(
          status: LocationAccessStatus.permissionDeniedForever,
        );
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationAccessResult(
          status: LocationAccessStatus.serviceDisabled,
        );
      }

      var isApproximate = false;
      try {
        final accuracyStatus = await Geolocator.getLocationAccuracy();
        isApproximate = accuracyStatus == LocationAccuracyStatus.reduced;
      } catch (_) {}

      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy:
              isApproximate ? LocationAccuracy.medium : LocationAccuracy.high,
          timeLimit: timeout,
        ),
      ).timeout(timeout);

      return LocationAccessResult(
        status: isApproximate
            ? LocationAccessStatus.approximate
            : LocationAccessStatus.precise,
        point: LocationPoint(lat: position.latitude, lng: position.longitude),
      );
    } on TimeoutException {
      return _lastKnownApproximateOrUnavailable();
    } on LocationServiceDisabledException {
      return const LocationAccessResult(
        status: LocationAccessStatus.serviceDisabled,
      );
    } catch (_) {
      return const LocationAccessResult(status: LocationAccessStatus.unavailable);
    }
  }

  Future<LocationAccessResult> _lastKnownApproximateOrUnavailable() async {
    try {
      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        return LocationAccessResult(
          status: LocationAccessStatus.approximate,
          point: LocationPoint(
            lat: lastKnown.latitude,
            lng: lastKnown.longitude,
          ),
        );
      }
    } catch (_) {}
    return const LocationAccessResult(status: LocationAccessStatus.unavailable);
  }

  Future<bool> openAppLocationSettings() => Geolocator.openAppSettings();

  Future<bool> openSystemLocationSettings() =>
      Geolocator.openLocationSettings();
}
