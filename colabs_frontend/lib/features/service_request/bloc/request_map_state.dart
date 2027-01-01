import 'package:equatable/equatable.dart';
import '../../profile/models/occupation_model.dart';
import '../models/address_suggestion.dart';

enum OccupationsStatus { initial, loading, loaded, error }

class RequestMapState extends Equatable {
  static const double limaLat = -12.046373;
  static const double limaLng = -77.042754;

  final OccupationsStatus occupationsStatus;
  final List<OccupationItem> occupations;
  final double pinLat;
  final double pinLng;
  final double? cameraTargetLat;
  final double? cameraTargetLng;
  final double cameraZoom;
  final int cameraMoveId;
  final String address;
  final bool loadingLocation;
  final bool loadingAddress;
  final bool loadingSuggestions;
  final List<AddressSuggestion> suggestions;
  final bool showSuggestions;
  final String? infoMessage;
  final int infoMessageId;
  final bool hasUserInteracted;
  final bool gpsResolved;
  final bool usingFallbackLocation;

  const RequestMapState({
    this.occupationsStatus = OccupationsStatus.initial,
    this.occupations = const [],
    this.pinLat = limaLat,
    this.pinLng = limaLng,
    this.cameraTargetLat,
    this.cameraTargetLng,
    this.cameraZoom = 13,
    this.cameraMoveId = 0,
    this.address = '',
    this.loadingLocation = false,
    this.loadingAddress = false,
    this.loadingSuggestions = false,
    this.suggestions = const [],
    this.showSuggestions = false,
    this.infoMessage,
    this.infoMessageId = 0,
    this.hasUserInteracted = false,
    this.gpsResolved = false,
    this.usingFallbackLocation = false,
  });

  RequestMapState copyWith({
    OccupationsStatus? occupationsStatus,
    List<OccupationItem>? occupations,
    double? pinLat,
    double? pinLng,
    double? cameraTargetLat,
    double? cameraTargetLng,
    bool clearCameraTarget = false,
    double? cameraZoom,
    int? cameraMoveId,
    String? address,
    bool? loadingLocation,
    bool? loadingAddress,
    bool? loadingSuggestions,
    List<AddressSuggestion>? suggestions,
    bool? showSuggestions,
    String? infoMessage,
    int? infoMessageId,
    bool clearInfoMessage = false,
    bool? hasUserInteracted,
    bool? gpsResolved,
    bool? usingFallbackLocation,
  }) {
    return RequestMapState(
      occupationsStatus: occupationsStatus ?? this.occupationsStatus,
      occupations: occupations ?? this.occupations,
      pinLat: pinLat ?? this.pinLat,
      pinLng: pinLng ?? this.pinLng,
      cameraTargetLat:
          clearCameraTarget ? null : (cameraTargetLat ?? this.cameraTargetLat),
      cameraTargetLng:
          clearCameraTarget ? null : (cameraTargetLng ?? this.cameraTargetLng),
      cameraZoom: cameraZoom ?? this.cameraZoom,
      cameraMoveId: cameraMoveId ?? this.cameraMoveId,
      address: address ?? this.address,
      loadingLocation: loadingLocation ?? this.loadingLocation,
      loadingAddress: loadingAddress ?? this.loadingAddress,
      loadingSuggestions: loadingSuggestions ?? this.loadingSuggestions,
      suggestions: suggestions ?? this.suggestions,
      showSuggestions: showSuggestions ?? this.showSuggestions,
      infoMessage: clearInfoMessage ? null : (infoMessage ?? this.infoMessage),
      infoMessageId: infoMessageId ?? this.infoMessageId,
      hasUserInteracted: hasUserInteracted ?? this.hasUserInteracted,
      gpsResolved: gpsResolved ?? this.gpsResolved,
      usingFallbackLocation:
          usingFallbackLocation ?? this.usingFallbackLocation,
    );
  }

  @override
  List<Object?> get props => [
        occupationsStatus,
        occupations,
        pinLat,
        pinLng,
        cameraTargetLat,
        cameraTargetLng,
        cameraZoom,
        cameraMoveId,
        address,
        loadingLocation,
        loadingAddress,
        loadingSuggestions,
        suggestions,
        showSuggestions,
        infoMessage,
        infoMessageId,
        hasUserInteracted,
        gpsResolved,
        usingFallbackLocation,
      ];
}

// Legacy aliases kept minimal for compatibility in tests/imports if any.
class RequestMapInitial extends RequestMapState {}

class RequestMapOccupationsLoading extends RequestMapState {
  const RequestMapOccupationsLoading()
      : super(occupationsStatus: OccupationsStatus.loading);
}

class RequestMapOccupationsLoaded extends RequestMapState {
  const RequestMapOccupationsLoaded({required List<OccupationItem> occupations})
      : super(occupationsStatus: OccupationsStatus.loaded, occupations: occupations);
}

class RequestMapError extends RequestMapState {
  final String message;
  const RequestMapError({required this.message})
      : super(occupationsStatus: OccupationsStatus.error);
}
