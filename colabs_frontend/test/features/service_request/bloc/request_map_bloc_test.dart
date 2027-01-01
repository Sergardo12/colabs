import 'dart:async';
import 'package:bloc_test/bloc_test.dart';
import 'package:colabs_frontend/core/services/location_service.dart';
import 'package:colabs_frontend/features/service_request/bloc/request_map_bloc.dart';
import 'package:colabs_frontend/features/service_request/bloc/request_map_event.dart';
import 'package:colabs_frontend/features/service_request/bloc/request_map_state.dart';
import 'package:colabs_frontend/features/service_request/data/map_geocoding_service.dart';
import 'package:colabs_frontend/features/service_request/data/places_autocomplete_service.dart';
import 'package:colabs_frontend/features/service_request/models/address_suggestion.dart';
import 'package:colabs_frontend/features/profile/data/become_colab_repository.dart';
import 'package:colabs_frontend/features/profile/models/occupation_model.dart';
import 'package:colabs_frontend/features/profile/data/become_colab_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBecomeColabRepository extends BecomeColabRepository {
  _FakeBecomeColabRepository()
      : super(
          becomeColabService: _FakeBecomeColabService(),
          secureStorage: const FlutterSecureStorage(),
        );
  @override
  Future<List<OccupationItem>> getOccupations() async => const [];
}

class _FakeBecomeColabService extends BecomeColabService {
  _FakeBecomeColabService() : super(Dio());
  @override
  Future<List<OccupationItem>> getOccupations() async => const [];
}

class _FakeMapGeocodingService extends MapGeocodingService {
  String? reverse;
  ({double lat, double lng, String address})? forward;
  @override
  Future<String?> getAddressFromCoordinates({required double lat, required double lng}) async => reverse;
  @override
  Future<({double lat, double lng, String address})?> getLocationFromAddress(String query) async => forward;
}

class _FakePlacesService extends PlacesAutocompleteService {
  List<AddressSuggestion> results = const [];
  ({double lat, double lng, String address})? details;
  @override
  Future<List<AddressSuggestion>> search(String query, {double? biasLat, double? biasLng}) async => results;
  @override
  Future<({double lat, double lng, String address})?> fetchPlaceDetails(String placeId) async => details;
  @override
  void startNewSession() {}
}

class _FakeLocationService extends LocationService {
  _FakeLocationService(this._result);
  LocationAccessResult _result;
  int openAppCalls = 0;
  int openSystemCalls = 0;
  void setResult(LocationAccessResult result) => _result = result;
  @override
  Future<LocationAccessResult> getCurrentLocationForMap({Duration timeout = const Duration(seconds: 10)}) async => _result;
  @override
  Future<bool> openAppLocationSettings() async { openAppCalls++; return true; }
  @override
  Future<bool> openSystemLocationSettings() async { openSystemCalls++; return true; }
}

class _ControllableLocationService extends LocationService {
  final Completer<LocationAccessResult> completer = Completer<LocationAccessResult>();
  @override
  Future<LocationAccessResult> getCurrentLocationForMap({Duration timeout = const Duration(seconds: 10)}) => completer.future;
}

RequestMapBloc _buildBloc({
  required LocationService location,
  _FakeMapGeocodingService? geocoding,
  _FakePlacesService? places,
}) {
  return RequestMapBloc(
    repository: _FakeBecomeColabRepository(),
    geocodingService: geocoding ?? _FakeMapGeocodingService(),
    placesService: places ?? _FakePlacesService(),
    locationService: location,
  );
}

void main() {
  group('RequestMapBloc ubicación', () {
    blocTest<RequestMapBloc, RequestMapState>(
      'precisa: centra mapa y rellena dirección',
      build: () {
        final geo = _FakeMapGeocodingService()..reverse = 'Av. Precisa 123, Lima';
        final loc = _FakeLocationService(const LocationAccessResult(
          status: LocationAccessStatus.precise,
          point: LocationPoint(lat: -12.1, lng: -77.02),
        ));
        return _buildBloc(location: loc, geocoding: geo);
      },
      act: (bloc) => bloc.add(const MapStarted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.showMap, true);
        expect(s.pinLat, -12.1);
        expect(s.pinLng, -77.02);
        expect(s.address, 'Av. Precisa 123, Lima');
        expect(s.locationIssue, LocationIssue.none);
        expect(s.canSubmit, true);
        expect(s.submitBlockReason, isNull);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'aproximada: centra pero no rellena dirección ni permite enviar',
      build: () {
        final geo = _FakeMapGeocodingService()..reverse = 'No debe usarse';
        final loc = _FakeLocationService(const LocationAccessResult(
          status: LocationAccessStatus.approximate,
          point: LocationPoint(lat: -12.2, lng: -77.03),
        ));
        return _buildBloc(location: loc, geocoding: geo);
      },
      act: (bloc) => bloc.add(const MapStarted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.showMap, true);
        expect(s.pinLat, -12.2);
        expect(s.address, '');
        expect(s.locationIssue, LocationIssue.approximate);
        expect(s.canSubmit, false);
        expect(s.submitBlockReason, isNotNull);
        expect(s.infoMessage, 'Ubicación aproximada, ajusta el pin');
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'GPS apagado: fallback Lima y requiere confirmar',
      build: () => _buildBloc(
        location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.serviceDisabled)),
      ),
      act: (bloc) => bloc.add(const MapStarted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.showMap, true);
        expect(s.pinLat, RequestMapState.limaLat);
        expect(s.locationIssue, LocationIssue.serviceDisabled);
        expect(s.canSubmit, false);
        expect(s.infoMessage, contains('GPS'));
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'permiso denegado permite reintentar',
      build: () => _buildBloc(
        location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.permissionDenied)),
      ),
      act: (bloc) => bloc.add(const MapStarted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.locationIssue, LocationIssue.permissionDenied);
        expect(bloc.state.locationAction, LocationAction.retry);
        expect(bloc.state.canSubmit, false);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'permiso denegado permanente ofrece ajustes de app',
      build: () => _buildBloc(
        location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.permissionDeniedForever)),
      ),
      act: (bloc) => bloc.add(const MapStarted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.locationIssue, LocationIssue.permissionDeniedForever);
        expect(bloc.state.locationAction, LocationAction.openAppSettings);
        expect(bloc.state.canSubmit, false);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'mover pin confirma punto y habilita envío',
      build: () => _buildBloc(
        location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.serviceDisabled)),
      ),
      act: (bloc) async {
        bloc.add(const MapStarted());
        await Future<void>.delayed(const Duration(milliseconds: 50));
        bloc.add(const MapCameraMoved(lat: -12.05, lng: -77.04));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.canSubmit, true);
        expect(bloc.state.locationIssue, LocationIssue.none);
        expect(bloc.state.requiresConfirmedPoint, false);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'Flujo C conserva dirección pre-rellenada y centra en ella',
      build: () {
        final geo = _FakeMapGeocodingService()
          ..forward = (lat: -12.3, lng: -77.05, address: 'Av. Antigua 10');
        return _buildBloc(
          location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.precise, point: LocationPoint(lat: -12.1, lng: -77.02))),
          geocoding: geo,
        );
      },
      act: (bloc) => bloc.add(const MapStarted(prefilledDirection: 'Av. Antigua 10', fetchCurrentLocation: false)),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.showMap, true);
        expect(s.address, 'Av. Antigua 10');
        expect(s.pinLat, -12.3);
        expect(s.pinLng, -77.05);
        expect(s.canSubmit, true);
        expect(s.locationIssue, LocationIssue.none);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'Flujo C no geocodable: mantiene dirección y pide confirmar punto',
      build: () {
        final geo = _FakeMapGeocodingService()..forward = null;
        return _buildBloc(location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.unavailable)), geocoding: geo);
      },
      act: (bloc) => bloc.add(const MapStarted(prefilledDirection: 'Dirección rara', fetchCurrentLocation: false)),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final s = bloc.state;
        expect(s.address, 'Dirección rara');
        expect(s.canSubmit, false);
        expect(s.requiresConfirmedPoint, true);
        expect(s.locationIssue, LocationIssue.unavailable);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'Mi ubicación fuerza recentrado aunque usuario haya interactuado',
      build: () {
        final geo = _FakeMapGeocodingService()..reverse = 'Ubicacion actual';
        return _buildBloc(
          location: _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.precise, point: LocationPoint(lat: -12.11, lng: -77.01))),
          geocoding: geo,
        );
      },
      act: (bloc) async {
        bloc.add(const MapStarted(initialLat: -12.5, initialLng: -77.5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const CurrentLocationRequested(force: true));
      },
      wait: const Duration(milliseconds: 80),
      verify: (bloc) {
        expect(bloc.state.pinLat, -12.11);
        expect(bloc.state.pinLng, -77.01);
        expect(bloc.state.canSubmit, true);
      },
    );

    blocTest<RequestMapBloc, RequestMapState>(
      'al volver de ajustes reintenta ubicación pendiente',
      build: () {
        final loc = _FakeLocationService(const LocationAccessResult(status: LocationAccessStatus.permissionDenied));
        return _buildBloc(location: loc);
      },
      act: (bloc) async {
        bloc.add(const MapStarted());
        await Future<void>.delayed(const Duration(milliseconds: 30));
        bloc.add(const LocationSettingsRequested(LocationSettingsTarget.app));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const LocationSettingsReturned());
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.awaitingLocationSettings, false);
      },
    );

    test('al iniciar Flujo A no muestra Lima antes de resolver ubicación', () async {
      final loc = _ControllableLocationService();
      final bloc = _buildBloc(location: loc);
      addTearDown(bloc.close);

      bloc.add(const MapStarted());
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(bloc.state.showMap, false);
      expect(bloc.state.loadingLocation, true);
      expect(bloc.state.cameraTargetLat, isNull);
      expect(bloc.state.cameraMoveId, 0);

      loc.completer.complete(const LocationAccessResult(
        status: LocationAccessStatus.precise,
        point: LocationPoint(lat: -12.12, lng: -77.09),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.state.showMap, true);
      expect(bloc.state.pinLat, -12.12);
      expect(bloc.state.pinLng, -77.09);
    });

    test('última ubicación conocida en timeout se trata como aproximada', () async {
      final loc = _FakeLocationService(const LocationAccessResult(
        status: LocationAccessStatus.approximate,
        point: LocationPoint(lat: -12.05, lng: -77.07),
      ));
      final bloc = _buildBloc(location: loc);
      addTearDown(bloc.close);

      bloc.add(const MapStarted());
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bloc.state.showMap, true);
      expect(bloc.state.locationIssue, LocationIssue.approximate);
      expect(bloc.state.address, '');
      expect(bloc.state.canSubmit, false);
    });
  });
}
