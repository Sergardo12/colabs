import 'package:google_places_sdk_plus/google_places_sdk_plus.dart';
import 'package:flutter/widgets.dart';
import '../models/address_suggestion.dart';

class PlacesAutocompleteService {
  static const _apiKey = String.fromEnvironment('GOOGLE_MAPS_API_KEY');
  static const LatLng _limaCenter = LatLng(lat: -12.046373, lng: -77.042754);

  FlutterGooglePlacesSdk? _places;
  bool _newSessionToken = true;

  Future<void> _ensureInitialized() async {
    if (_apiKey.isEmpty) {
      throw const PlacesApiKeyMissingException();
    }
    _places ??= FlutterGooglePlacesSdk(
      _apiKey,
      locale: const Locale('es', 'PE'),
    );
  }

  Future<List<AddressSuggestion>> search(
    String query, {
    double? biasLat,
    double? biasLng,
  }) async {
    await _ensureInitialized();
    final result = await _places!.findAutocompletePredictions(
      query,
      countries: const ['pe'],
      newSessionToken: _newSessionToken,
      locationBias: _biasFor(biasLat, biasLng),
    );
    _newSessionToken = false;
    return result.predictions
        .where((p) => (p.placeId ?? '').isNotEmpty)
        .map(
          (p) => AddressSuggestion(
            placeId: p.placeId!,
            primaryText: p.primaryText ?? '',
            secondaryText: p.secondaryText ?? '',
            fullText: p.fullText ??
                [p.primaryText, p.secondaryText]
                    .whereType<String>()
                    .where((s) => s.trim().isNotEmpty)
                    .join(', '),
          ),
        )
        .toList();
  }

  Future<({double lat, double lng, String address})?> fetchPlaceDetails(
    String placeId,
  ) async {
    await _ensureInitialized();
    final result = await _places!.fetchPlace(
      placeId,
      fields: const [PlaceField.Location, PlaceField.FormattedAddress],
    );
    _newSessionToken = true;
    final place = result.place;
    final latLng = place?.latLng;
    if (latLng == null) return null;
    final address = (place?.address ?? '').trim();
    return (lat: latLng.lat, lng: latLng.lng, address: address);
  }

  void startNewSession() {
    _newSessionToken = true;
  }

  LatLngBounds _biasFor(double? lat, double? lng) {
    final center = lat != null && lng != null
        ? LatLng(lat: lat, lng: lng)
        : _limaCenter;
    const delta = 0.45;
    return LatLngBounds(
      southwest: LatLng(lat: center.lat - delta, lng: center.lng - delta),
      northeast: LatLng(lat: center.lat + delta, lng: center.lng + delta),
    );
  }
}

class PlacesApiKeyMissingException implements Exception {
  const PlacesApiKeyMissingException();
}
