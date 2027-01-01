import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';
import '../../../core/services/location_service.dart';
import '../../profile/data/become_colab_repository.dart';
import '../data/map_geocoding_service.dart';
import '../data/places_autocomplete_service.dart';
import '../models/address_suggestion.dart';
import 'request_map_event.dart';
import 'request_map_state.dart';

EventTransformer<E> _debounce<E>(Duration duration) {
  return (events, mapper) => events.debounceTime(duration).switchMap(mapper);
}

class RequestMapBloc extends Bloc<RequestMapEvent, RequestMapState> {
  final BecomeColabRepository _repository;
  final MapGeocodingService _geocodingService;
  final PlacesAutocompleteService _placesService;
  final LocationService _locationService;

  bool _forceAfterSettings = false;

  RequestMapBloc({
    required BecomeColabRepository repository,
    required MapGeocodingService geocodingService,
    required PlacesAutocompleteService placesService,
    required LocationService locationService,
  })  : _repository = repository,
        _geocodingService = geocodingService,
        _placesService = placesService,
        _locationService = locationService,
        super(const RequestMapState()) {
    on<OccupationsLoadRequested>(_onOccupationsLoadRequested);
    on<MapStarted>(_onMapStarted);
    on<CurrentLocationRequested>(_onCurrentLocationRequested);
    on<MapCameraMoved>(_onMapCameraMoved);
    on<MapCameraIdle>(_onMapCameraIdle);
    on<AddressQueryChanged>(
      _onAddressQueryChanged,
      transformer: _debounce(const Duration(milliseconds: 450)),
    );
    on<SuggestionSelected>(_onSuggestionSelected);
    on<LocationSettingsRequested>(_onLocationSettingsRequested);
    on<LocationSettingsReturned>(_onLocationSettingsReturned);
  }

  Future<void> _onOccupationsLoadRequested(
    OccupationsLoadRequested event,
    Emitter<RequestMapState> emit,
  ) async {
    emit(state.copyWith(occupationsStatus: OccupationsStatus.loading));
    try {
      final occupations = await _repository.getOccupations();
      emit(
        state.copyWith(
          occupationsStatus: OccupationsStatus.loaded,
          occupations: occupations,
        ),
      );
    } catch (_) {
      emit(state.copyWith(occupationsStatus: OccupationsStatus.error));
    }
  }

  Future<void> _onMapStarted(
    MapStarted event,
    Emitter<RequestMapState> emit,
  ) async {
    _forceAfterSettings = false;
    final hasInitialCoords =
        event.initialLat != null && event.initialLng != null;
    final initialLat = event.initialLat ?? RequestMapState.limaLat;
    final initialLng = event.initialLng ?? RequestMapState.limaLng;
    final prefilled = (event.prefilledDirection ?? '').trim();

    if (!hasInitialCoords && event.fetchCurrentLocation) {
      emit(
        state.copyWith(
          pinLat: initialLat,
          pinLng: initialLng,
          clearCameraTarget: true,
          cameraZoom: 13,
          address: prefilled,
          loadingAddress: false,
          loadingLocation: true,
          loadingSuggestions: false,
          suggestions: const <AddressSuggestion>[],
          showSuggestions: false,
          gpsResolved: false,
          usingFallbackLocation: false,
          clearInfoMessage: true,
          hasUserInteracted: false,
          locationIssue: LocationIssue.none,
          awaitingLocationSettings: false,
          requiresConfirmedPoint: false,
          clearSubmitBlockReason: true,
          reverseGeocodeOnIdle: false,
          showMap: false,
        ),
      );
      add(const CurrentLocationRequested());
      return;
    }

    if (prefilled.isNotEmpty) {
      emit(
        state.copyWith(
          pinLat: initialLat,
          pinLng: initialLng,
          clearCameraTarget: true,
          cameraZoom: 13,
          address: prefilled,
          loadingAddress: true,
          loadingLocation: false,
          loadingSuggestions: false,
          suggestions: const <AddressSuggestion>[],
          showSuggestions: false,
          gpsResolved: false,
          usingFallbackLocation: false,
          clearInfoMessage: true,
          hasUserInteracted: false,
          locationIssue: LocationIssue.none,
          awaitingLocationSettings: false,
          requiresConfirmedPoint: false,
          clearSubmitBlockReason: true,
          reverseGeocodeOnIdle: false,
          showMap: false,
        ),
      );
      await _centerOnAddress(prefilled, emit, keepAddress: prefilled);
      return;
    }

    emit(
      state.copyWith(
        pinLat: initialLat,
        pinLng: initialLng,
        cameraTargetLat: initialLat,
        cameraTargetLng: initialLng,
        cameraZoom: hasInitialCoords ? 15 : 13,
        cameraMoveId: state.cameraMoveId + 1,
        address: prefilled,
        loadingAddress: false,
        loadingLocation: false,
        loadingSuggestions: false,
        suggestions: const <AddressSuggestion>[],
        showSuggestions: false,
        gpsResolved: hasInitialCoords,
        usingFallbackLocation: false,
        clearInfoMessage: true,
        hasUserInteracted: false,
        locationIssue: LocationIssue.none,
        awaitingLocationSettings: false,
        requiresConfirmedPoint: false,
        clearSubmitBlockReason: true,
        reverseGeocodeOnIdle: false,
        showMap: hasInitialCoords,
      ),
    );

    if (hasInitialCoords) {
      if (prefilled.isEmpty) {
        emit(state.copyWith(reverseGeocodeOnIdle: true));
        add(const MapCameraIdle());
      }
      return;
    }

    emit(state.copyWith(showMap: true));
  }

  Future<void> _onCurrentLocationRequested(
    CurrentLocationRequested event,
    Emitter<RequestMapState> emit,
  ) async {
    final canApply = event.force ||
        !state.hasUserInteracted ||
        state.usingFallbackLocation;
    if (!canApply) {
      emit(state.copyWith(loadingLocation: false));
      return;
    }

    _forceAfterSettings = event.force;
    emit(
      state.copyWith(
        loadingLocation: true,
        clearInfoMessage: true,
        locationIssue: LocationIssue.none,
      ),
    );

    final result = await _locationService.getCurrentLocationForMap(
      timeout: const Duration(seconds: 10),
    );

    final canApplyAfter = event.force ||
        !state.hasUserInteracted ||
        state.usingFallbackLocation;
    if (!canApplyAfter) {
      emit(state.copyWith(loadingLocation: false));
      return;
    }

    switch (result.status) {
      case LocationAccessStatus.precise:
        final point = result.point!;
        emit(
          state.copyWith(
            pinLat: point.lat,
            pinLng: point.lng,
            cameraTargetLat: point.lat,
            cameraTargetLng: point.lng,
            cameraZoom: 16,
            cameraMoveId: state.cameraMoveId + 1,
            loadingLocation: false,
            gpsResolved: true,
            usingFallbackLocation: false,
            hasUserInteracted: false,
            locationIssue: LocationIssue.none,
            requiresConfirmedPoint: false,
            clearSubmitBlockReason: true,
            clearInfoMessage: true,
            reverseGeocodeOnIdle: true,
            showMap: true,
          ),
        );
        add(const MapCameraIdle());
        return;
      case LocationAccessStatus.approximate:
        final point = result.point!;
        emit(
          state.copyWith(
            pinLat: point.lat,
            pinLng: point.lng,
            cameraTargetLat: point.lat,
            cameraTargetLng: point.lng,
            cameraZoom: 16,
            cameraMoveId: state.cameraMoveId + 1,
            address: '',
            loadingLocation: false,
            loadingAddress: false,
            gpsResolved: true,
            usingFallbackLocation: false,
            hasUserInteracted: false,
            locationIssue: LocationIssue.approximate,
            requiresConfirmedPoint: true,
            submitBlockReason:
                'Ubicación aproximada. Ajusta el pin o elige una sugerencia para confirmar el punto.',
            infoMessage: 'Ubicación aproximada, ajusta el pin',
            infoMessageId: state.infoMessageId + 1,
            reverseGeocodeOnIdle: false,
            showMap: true,
          ),
        );
        return;
      case LocationAccessStatus.serviceDisabled:
        _emitFallback(
          emit,
          message: 'Activa la ubicación (GPS) para usar tu ubicación actual.',
          issue: LocationIssue.serviceDisabled,
          force: event.force,
        );
        return;
      case LocationAccessStatus.permissionDenied:
        _emitFallback(
          emit,
          message: 'Permiso de ubicación denegado. Puedes reintentar.',
          issue: LocationIssue.permissionDenied,
          force: event.force,
        );
        return;
      case LocationAccessStatus.permissionDeniedForever:
        _emitFallback(
          emit,
          message:
              'Permiso de ubicación denegado permanentemente. Actívalo en ajustes.',
          issue: LocationIssue.permissionDeniedForever,
          force: event.force,
        );
        return;
      case LocationAccessStatus.unavailable:
        _emitFallback(
          emit,
          message:
              'No se pudo obtener tu ubicación. Se usó Lima como referencia.',
          issue: LocationIssue.unavailable,
          force: event.force,
        );
        return;
    }
  }

  void _emitFallback(
    Emitter<RequestMapState> emit, {
    required String message,
    required LocationIssue issue,
    bool force = false,
  }) {
    final moveToLima = !state.hasUserInteracted;
    emit(
      state.copyWith(
        loadingLocation: false,
        gpsResolved: true,
        usingFallbackLocation: moveToLima,
        pinLat: moveToLima ? RequestMapState.limaLat : null,
        pinLng: moveToLima ? RequestMapState.limaLng : null,
        cameraTargetLat: moveToLima ? RequestMapState.limaLat : null,
        cameraTargetLng: moveToLima ? RequestMapState.limaLng : null,
        cameraZoom: moveToLima ? 12 : null,
        cameraMoveId: moveToLima ? state.cameraMoveId + 1 : null,
        infoMessage: message,
        infoMessageId: state.infoMessageId + 1,
        locationIssue: issue,
        requiresConfirmedPoint: moveToLima ? true : state.requiresConfirmedPoint,
        submitBlockReason: moveToLima
            ? 'No se pudo obtener tu ubicación. Ajusta el pin o elige una sugerencia antes de enviar.'
            : state.submitBlockReason,
        reverseGeocodeOnIdle: false,
        address: moveToLima ? '' : state.address,
        showMap: true,
      ),
    );
  }

  void _onMapCameraMoved(
    MapCameraMoved event,
    Emitter<RequestMapState> emit,
  ) {
    emit(
      state.copyWith(
        pinLat: event.lat,
        pinLng: event.lng,
        hasUserInteracted: true,
        usingFallbackLocation: false,
        locationIssue: LocationIssue.none,
        requiresConfirmedPoint: false,
        clearSubmitBlockReason: true,
        reverseGeocodeOnIdle: true,
      ),
    );
  }

  Future<void> _onMapCameraIdle(
    MapCameraIdle event,
    Emitter<RequestMapState> emit,
  ) async {
    if (!state.reverseGeocodeOnIdle) {
      emit(state.copyWith(loadingAddress: false));
      return;
    }
    emit(state.copyWith(loadingAddress: true));
    try {
      final address = await _geocodingService.getAddressFromCoordinates(
        lat: state.pinLat,
        lng: state.pinLng,
      );
      if (address != null && address.trim().isNotEmpty) {
        emit(state.copyWith(address: address, loadingAddress: false));
      } else {
        emit(state.copyWith(loadingAddress: false));
      }
    } catch (_) {
      emit(state.copyWith(loadingAddress: false));
    }
  }

  Future<void> _onAddressQueryChanged(
    AddressQueryChanged event,
    Emitter<RequestMapState> emit,
  ) async {
    final query = event.query.trim();
    if (query.length < 3) {
      _placesService.startNewSession();
      emit(
        state.copyWith(
          loadingSuggestions: false,
          suggestions: const <AddressSuggestion>[],
          showSuggestions: false,
        ),
      );
      return;
    }

    emit(state.copyWith(loadingSuggestions: true, showSuggestions: true));
    try {
      final results = await _placesService.search(
        query,
        biasLat: state.pinLat,
        biasLng: state.pinLng,
      );
      emit(
        state.copyWith(
          loadingSuggestions: false,
          suggestions: results,
          showSuggestions: results.isNotEmpty,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          loadingSuggestions: false,
          suggestions: const <AddressSuggestion>[],
          showSuggestions: false,
        ),
      );
    }
  }

  Future<void> _onSuggestionSelected(
    SuggestionSelected event,
    Emitter<RequestMapState> emit,
  ) async {
    emit(
      state.copyWith(
        loadingAddress: true,
        showSuggestions: false,
        suggestions: const <AddressSuggestion>[],
        address: event.fullText,
        hasUserInteracted: true,
        reverseGeocodeOnIdle: false,
      ),
    );
    try {
      final details = await _placesService.fetchPlaceDetails(event.placeId);
      if (details == null) {
        emit(state.copyWith(loadingAddress: false));
        return;
      }
      emit(
        state.copyWith(
          pinLat: details.lat,
          pinLng: details.lng,
          cameraTargetLat: details.lat,
          cameraTargetLng: details.lng,
          cameraZoom: 18,
          cameraMoveId: state.cameraMoveId + 1,
          address: event.fullText,
          loadingAddress: false,
          hasUserInteracted: true,
          usingFallbackLocation: false,
          locationIssue: LocationIssue.none,
          requiresConfirmedPoint: false,
          clearSubmitBlockReason: true,
          reverseGeocodeOnIdle: false,
          showMap: true,
        ),
      );
    } catch (_) {
      emit(state.copyWith(loadingAddress: false));
    }
  }

  Future<void> _centerOnAddress(
    String address,
    Emitter<RequestMapState> emit, {
    String? keepAddress,
  }) async {
    emit(state.copyWith(loadingAddress: true));
    try {
      final result = await _geocodingService
          .getLocationFromAddress('$address, Perú')
          .timeout(const Duration(seconds: 8));
      if (result == null) {
        emit(
          state.copyWith(
            loadingAddress: false,
            address: keepAddress ?? address,
            hasUserInteracted: false,
            requiresConfirmedPoint: true,
            submitBlockReason:
                'No pudimos ubicar esa dirección. Ajusta el pin o elige una sugerencia antes de enviar.',
            locationIssue: LocationIssue.unavailable,
            infoMessage:
                'No pudimos ubicar esa dirección. Ajusta el pin o elige una sugerencia.',
            infoMessageId: state.infoMessageId + 1,
            reverseGeocodeOnIdle: false,
            showMap: true,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          pinLat: result.lat,
          pinLng: result.lng,
          cameraTargetLat: result.lat,
          cameraTargetLng: result.lng,
          cameraZoom: 16,
          cameraMoveId: state.cameraMoveId + 1,
          address: keepAddress ?? result.address,
          loadingAddress: false,
          hasUserInteracted: false,
          usingFallbackLocation: false,
          locationIssue: LocationIssue.none,
          requiresConfirmedPoint: false,
          clearSubmitBlockReason: true,
          clearInfoMessage: true,
          reverseGeocodeOnIdle: false,
          showMap: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          loadingAddress: false,
          address: keepAddress ?? address,
          hasUserInteracted: false,
          requiresConfirmedPoint: true,
          submitBlockReason:
              'No pudimos ubicar esa dirección. Ajusta el pin o elige una sugerencia antes de enviar.',
          locationIssue: LocationIssue.unavailable,
          infoMessage:
              'No pudimos ubicar esa dirección. Ajusta el pin o elige una sugerencia.',
          infoMessageId: state.infoMessageId + 1,
          reverseGeocodeOnIdle: false,
          showMap: true,
        ),
      );
    }
  }

  Future<void> _onLocationSettingsRequested(
    LocationSettingsRequested event,
    Emitter<RequestMapState> emit,
  ) async {
    final opened = event.target == LocationSettingsTarget.app
        ? await _locationService.openAppLocationSettings()
        : await _locationService.openSystemLocationSettings();
    if (opened) {
      emit(state.copyWith(awaitingLocationSettings: true));
    }
  }

  Future<void> _onLocationSettingsReturned(
    LocationSettingsReturned event,
    Emitter<RequestMapState> emit,
  ) async {
    if (!state.awaitingLocationSettings) return;
    emit(state.copyWith(awaitingLocationSettings: false));
    add(CurrentLocationRequested(force: _forceAfterSettings));
  }
}
