import 'package:geocoding/geocoding.dart';

class MapGeocodingService {
  final Geocoding? _geocoding;

  MapGeocodingService({Geocoding? geocoding}) : _geocoding = geocoding;

  Geocoding get _resolved => _geocoding ?? Geocoding();

  Future<String?> getAddressFromCoordinates({
    required double lat,
    required double lng,
  }) async {
    final placemarks = await _resolved.placemarkFromCoordinates(lat, lng);
    if (placemarks.isEmpty) return null;
    return _formatPlacemark(placemarks.first);
  }

  Future<({double lat, double lng, String address})?> getLocationFromAddress(
    String query,
  ) async {
    final locations = await _resolved.locationFromAddress(query);
    if (locations.isEmpty) return null;
    final location = locations.first;
    final address = await getAddressFromCoordinates(
      lat: location.latitude,
      lng: location.longitude,
    );
    return (
      lat: location.latitude,
      lng: location.longitude,
      address: address ?? query,
    );
  }

  String _formatPlacemark(Placemark place) {
    final parts = <String>[
      if ((place.street ?? '').trim().isNotEmpty) place.street!.trim(),
      if ((place.subLocality ?? '').trim().isNotEmpty) place.subLocality!.trim(),
      if ((place.locality ?? '').trim().isNotEmpty) place.locality!.trim(),
      if ((place.administrativeArea ?? '').trim().isNotEmpty)
        place.administrativeArea!.trim(),
      if ((place.country ?? '').trim().isNotEmpty) place.country!.trim(),
    ];
    final seen = <String>{};
    final unique = <String>[];
    for (final part in parts) {
      final key = part.toLowerCase();
      if (seen.add(key)) unique.add(part);
    }
    return unique.join(', ');
  }
}
