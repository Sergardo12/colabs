import 'package:equatable/equatable.dart';

abstract class RequestMapEvent extends Equatable {
  const RequestMapEvent();

  @override
  List<Object?> get props => [];
}

class OccupationsLoadRequested extends RequestMapEvent {
  const OccupationsLoadRequested();
}

class MapStarted extends RequestMapEvent {
  final double? initialLat;
  final double? initialLng;
  final String? prefilledDirection;
  final bool fetchCurrentLocation;

  const MapStarted({
    this.initialLat,
    this.initialLng,
    this.prefilledDirection,
    this.fetchCurrentLocation = true,
  });

  @override
  List<Object?> get props => [
        initialLat,
        initialLng,
        prefilledDirection,
        fetchCurrentLocation,
      ];
}

class CurrentLocationRequested extends RequestMapEvent {
  final bool force;

  const CurrentLocationRequested({this.force = false});

  @override
  List<Object?> get props => [force];
}

class MapCameraMoved extends RequestMapEvent {
  final double lat;
  final double lng;

  const MapCameraMoved({required this.lat, required this.lng});

  @override
  List<Object?> get props => [lat, lng];
}

class MapCameraIdle extends RequestMapEvent {
  const MapCameraIdle();
}

class AddressQueryChanged extends RequestMapEvent {
  final String query;

  const AddressQueryChanged(this.query);

  @override
  List<Object?> get props => [query];
}

class SuggestionSelected extends RequestMapEvent {
  final String placeId;
  final String fullText;

  const SuggestionSelected({required this.placeId, required this.fullText});

  @override
  List<Object?> get props => [placeId, fullText];
}

enum LocationSettingsTarget { app, system }

class LocationSettingsRequested extends RequestMapEvent {
  final LocationSettingsTarget target;

  const LocationSettingsRequested(this.target);

  @override
  List<Object?> get props => [target];
}

class LocationSettingsReturned extends RequestMapEvent {
  const LocationSettingsReturned();
}
