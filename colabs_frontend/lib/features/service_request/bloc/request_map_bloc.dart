import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rxdart/rxdart.dart';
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
  final Future<({double lat, double lng})?> Function() _currentLocationProvider;

  RequestMapBloc({
    required BecomeColabRepository repository,
    required MapGeocodingService geocodingService,
    required PlacesAutocompleteService placesService,
    required Future<({double lat, double lng})?> Function()
        currentLocationProvider,
  })  : _repository = repository,
        _geocodingService = geocodingService,
        _placesService = placesService,
        _currentLocationProvider = currentLocationProvider,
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
    final hasInitialCoords = event.initialLat != null && event.initialLng != null;
    final initialLat = event.initialLat ?? RequestMapState.limaLat;
    final initialLng = event.initialLng ?? RequestMapState.limaLng;
    final prefilled = (event.prefilledDirection ?? '').trim();

    emit(
      state.copyWith(
        pinLat: initialLat,
        pinLng: initialLng,
        cameraTargetLat: initialLat,
        cameraTargetLng: initialLng,
        cameraZoom: 15,
        cameraMoveId: state.cameraMoveId + 1,
        address: prefilled,
        loadingAddress: false,
        loadingLocation: false,
        loadingSuggestions: false,
        suggestions: const <AddressSuggestion>[],
        showSuggestions: false,
        gpsResolved: false,
        usingFallbackLocation: false,
        clearInfoMessage: true,
        hasUserInteracted: hasInitialCoords || prefilled.isNotEmpty,
      ),
    );

    if (hasInitialCoords) {
      add(const MapCameraIdle());
      return;
    }

    if (prefilled.isNotEmpty) {
      await _centerOnAddress(prefilled, emit, keepAddress: prefilled);
      return;
    }

    if (event.fetchCurrentLocation) {
      add(const CurrentLocationRequested());
    }
  }

  Future<void> _onCurrentLocationRequested(
    CurrentLocationRequested event,
    Emitter<RequestMapState> emit,
  ) async {
    emit(state.copyWith(loadingLocation: true, clearInfoMessage: true));
    try {
      final position = await _currentLocationProvider()
          .timeout(const Duration(seconds: 8));
      if (position == null) {
        _emitFallback(emit, 'Activa el GPS para usar tu ubicación actual.');
        return;
      }
      if (state.hasUserInteracted && !state.usingFallbackLocation) {
        emit(state.copyWith(loadingLocation: false, gpsResolved: true));
        return;
      }
      emit(
        state.copyWith(
          pinLat: position.lat,
          pinLng: position.lng,
          cameraTargetLat: position.lat,
          cameraTargetLng: position.lng,
          cameraZoom: 15,
          cameraMoveId: state.cameraMoveId + 1,
          loadingLocation: false,
          gpsResolved: true,
          usingFallbackLocation: false,
          hasUserInteracted: false,
          clearInfoMessage: true,
        ),
      );
      add(const MapCameraIdle());
    } catch (_) {
      _emitFallback(emit, 'No se pudo obtener tu ubicación. Se usó Lima como referencia.');
    }
  }

  void _emitFallback(Emitter<RequestMapState> emit, String message) {
    final shouldMoveCamera = !state.hasUserInteracted;
    emit(
      state.copyWith(
        loadingLocation: false,
        gpsResolved: true,
        usingFallbackLocation: shouldMoveCamera,
        pinLat: shouldMoveCamera ? RequestMapState.limaLat : null,
        pinLng: shouldMoveCamera ? RequestMapState.limaLng : null,
        cameraTargetLat: shouldMoveCamera ? RequestMapState.limaLat : null,
        cameraTargetLng: shouldMoveCamera ? RequestMapState.limaLng : null,
        cameraZoom: shouldMoveCamera ? 13 : null,
        cameraMoveId: shouldMoveCamera ? state.cameraMoveId + 1 : null,
        infoMessage: message,
        infoMessageId: state.infoMessageId + 1,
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
      ),
    );
  }

  Future<void> _onMapCameraIdle(
    MapCameraIdle event,
    Emitter<RequestMapState> emit,
  ) async {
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
          cameraZoom: 16,
          cameraMoveId: state.cameraMoveId + 1,
          address: details.address.isNotEmpty ? details.address : event.fullText,
          loadingAddress: false,
          hasUserInteracted: true,
          usingFallbackLocation: false,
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
        emit(state.copyWith(loadingAddress: false, address: keepAddress ?? address));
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
          hasUserInteracted: true,
          usingFallbackLocation: false,
        ),
      );
    } catch (_) {
      emit(state.copyWith(loadingAddress: false, address: keepAddress ?? address));
    }
  }
}
