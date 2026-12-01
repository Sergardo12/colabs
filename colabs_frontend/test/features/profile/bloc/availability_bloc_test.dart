import 'package:colabs_frontend/core/network/api_client.dart';
import 'package:colabs_frontend/core/services/location_service.dart';
import 'package:colabs_frontend/features/profile/bloc/availability_bloc.dart';
import 'package:colabs_frontend/features/profile/bloc/availability_event.dart';
import 'package:colabs_frontend/features/profile/bloc/availability_state.dart';
import 'package:colabs_frontend/features/profile/data/availability_repository.dart';
import 'package:colabs_frontend/features/profile/data/profile_repository.dart';
import 'package:colabs_frontend/features/profile/data/profile_service.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

class _FakeLocationService extends LocationService {
  LocationPoint? point;
  final List<LocationAccuracy> accuracies = <LocationAccuracy>[];

  @override
  Future<LocationPoint?> getCurrentPosition({
    LocationAccuracy accuracy = LocationAccuracy.medium,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    accuracies.add(accuracy);
    return point;
  }
}

class _FakeAvailabilityRepository extends AvailabilityRepository {
  _FakeAvailabilityRepository()
    : super(
        profileRepository: ProfileRepository(
          profileService: ProfileService(ApiClient.create()),
          secureStorage: const FlutterSecureStorage(),
        ),
      );

  bool persisted = false;
  final List<LocationPoint> published = <LocationPoint>[];
  int deactivateCalls = 0;

  @override
  Future<bool> isOnline() async => persisted;

  @override
  Future<void> setOnline(bool online) async => persisted = online;

  @override
  Future<void> publishLocation({
    required double lat,
    required double lng,
  }) async {
    published.add(LocationPoint(lat: lat, lng: lng));
  }

  @override
  Future<void> deactivate() async => deactivateCalls++;
}

void main() {
  late _FakeAvailabilityRepository repository;
  late _FakeLocationService locationService;

  final point = LocationPoint(lat: -12.046, lng: -77.042);

  setUp(() {
    repository = _FakeAvailabilityRepository();
    locationService = _FakeLocationService()..point = point;
  });

  AvailabilityBloc buildBloc() => AvailabilityBloc(
    repository: repository,
    locationService: locationService,
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'toggle ON publica y persiste',
    build: buildBloc,
    act: (bloc) => bloc.add(const AvailabilityToggleRequested(true)),
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(repository.published, hasLength(1));
      expect(repository.published.first.lat, point.lat);
      expect(repository.persisted, isTrue);
      expect(locationService.accuracies, [LocationAccuracy.high]);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'permiso denegado deja offline con error y no publica',
    setUp: () => locationService.point = null,
    build: buildBloc,
    act: (bloc) => bloc.add(const AvailabilityToggleRequested(true)),
    expect: () => [
      const AvailabilityState(isUpdating: true),
      isA<AvailabilityState>().having((s) => s.error, 'error', isNotNull),
    ],
    verify: (_) {
      expect(repository.published, isEmpty);
      expect(repository.persisted, isFalse);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'toggle OFF desactiva y persiste',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      bloc.add(const AvailabilityRestoreRequested());
      await bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityToggleRequested(false));
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
      const AvailabilityState(isOnline: false),
    ],
    verify: (_) {
      expect(repository.deactivateCalls, 1);
      expect(repository.persisted, isFalse);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'heartbeat ignorado cuando el estado es offline',
    build: buildBloc,
    act: (bloc) => bloc.add(const AvailabilityHeartbeatTicked()),
    expect: () => [],
    verify: (_) {
      expect(repository.published, isEmpty);
      expect(locationService.accuracies, isEmpty);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'Cleared cancela eficazmente el heartbeat y persiste OFF',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      bloc.add(const AvailabilityRestoreRequested());
      await bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityCleared());
      await bloc.stream.firstWhere((s) => !s.isOnline && !s.isUpdating);
      bloc.add(const AvailabilityHeartbeatTicked());
      await Future<void>.delayed(Duration.zero);
    },
    verify: (_) {
      expect(repository.persisted, isFalse);
      expect(repository.published, hasLength(1));
      expect(locationService.accuracies, [LocationAccuracy.high]);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'Resume no re-publica si el estado persistido es OFF',
    build: buildBloc,
    act: (bloc) => bloc.add(const AvailabilityResumeRequested()),
    expect: () => [],
    verify: (_) {
      expect(repository.published, isEmpty);
      expect(locationService.accuracies, isEmpty);
    },
  );

  blocTest<AvailabilityBloc, AvailabilityState>(
    'Resume re-publica si el estado persistido es ON',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) => bloc.add(const AvailabilityResumeRequested()),
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(repository.published, hasLength(1));
      expect(locationService.accuracies, [LocationAccuracy.high]);
    },
  );

  late bool activeAfterToggleRestore;
  blocTest<AvailabilityBloc, AvailabilityState>(
    'Restore después de Toggle ON no pide ubicación ni publica de nuevo',
    build: buildBloc,
    act: (bloc) async {
      final firstOnline = bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityToggleRequested(true));
      await firstOnline;
      bloc.add(const AvailabilityRestoreRequested());
      await Future<void>.delayed(Duration.zero);
      activeAfterToggleRestore = bloc.heartbeatActive;
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(locationService.accuracies, hasLength(1));
      expect(repository.published, hasLength(1));
      expect(activeAfterToggleRestore, isTrue);
    },
  );

  late bool activeAfterColdRestore;
  blocTest<AvailabilityBloc, AvailabilityState>(
    'Restore en cold start activa una sola vez y deja el timer activo',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      final firstOnline = bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityRestoreRequested());
      await firstOnline;
      activeAfterColdRestore = bloc.heartbeatActive;
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(locationService.accuracies, [LocationAccuracy.high]);
      expect(repository.published, hasLength(1));
      expect(repository.persisted, isTrue);
      expect(activeAfterColdRestore, isTrue);
    },
  );

  late bool activeAfterPause;
  blocTest<AvailabilityBloc, AvailabilityState>(
    'Restore tras Pause no hace nada aunque el estado siga online',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      final firstOnline = bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityRestoreRequested());
      await firstOnline;
      bloc.add(const AvailabilityPauseRequested());
      await Future<void>.delayed(Duration.zero);
      activeAfterPause = bloc.heartbeatActive;
      bloc.add(const AvailabilityRestoreRequested());
      await Future<void>.delayed(Duration.zero);
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (bloc) {
      expect(locationService.accuracies, [LocationAccuracy.high]);
      expect(repository.published, hasLength(1));
      expect(bloc.state.isOnline, isTrue);
      expect(activeAfterPause, isFalse);
    },
  );

  late bool activeAfterResume;
  blocTest<AvailabilityBloc, AvailabilityState>(
    'Resume tras Pause con estado ON re-publica y reinicia el timer',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      final firstOnline = bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityRestoreRequested());
      await firstOnline;
      bloc.add(const AvailabilityPauseRequested());
      await Future<void>.delayed(Duration.zero);

      final resumeUpdating = bloc.stream.firstWhere((s) => s.isUpdating);
      final resumeOnline = bloc.stream.firstWhere(
        (s) => s.isOnline && !s.isUpdating,
      );
      bloc.add(const AvailabilityResumeRequested());
      await resumeUpdating;
      await resumeOnline;
      activeAfterResume = bloc.heartbeatActive;
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
      const AvailabilityState(isOnline: true, isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(locationService.accuracies, [
        LocationAccuracy.high,
        LocationAccuracy.high,
      ]);
      expect(repository.published, hasLength(2));
      expect(activeAfterResume, isTrue);
    },
  );

  late bool activeAfterDuplicateResume;
  blocTest<AvailabilityBloc, AvailabilityState>(
    'Resume duplicado sin Pause no genera una segunda publicación',
    setUp: () => repository.persisted = true,
    build: buildBloc,
    act: (bloc) async {
      final firstOnline = bloc.stream.firstWhere((s) => s.isOnline);
      bloc.add(const AvailabilityRestoreRequested());
      await firstOnline;
      bloc.add(const AvailabilityResumeRequested());
      bloc.add(const AvailabilityResumeRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      activeAfterDuplicateResume = bloc.heartbeatActive;
    },
    expect: () => [
      const AvailabilityState(isUpdating: true),
      const AvailabilityState(isOnline: true),
    ],
    verify: (_) {
      expect(locationService.accuracies, [LocationAccuracy.high]);
      expect(repository.published, hasLength(1));
      expect(activeAfterDuplicateResume, isTrue);
    },
  );
}
