import 'package:colabs_frontend/core/network/api_client.dart';
import 'package:colabs_frontend/features/profile/bloc/suggestion_service_bloc.dart';
import 'package:colabs_frontend/features/profile/bloc/suggestion_service_event.dart';
import 'package:colabs_frontend/features/profile/bloc/suggestion_service_state.dart';
import 'package:colabs_frontend/features/profile/data/support_repository.dart';
import 'package:colabs_frontend/features/profile/data/support_service.dart';
import 'package:colabs_frontend/features/profile/models/suggestion_cooldown_status.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSupportRepository extends SupportRepository {
  _FakeSupportRepository({
    this.cooldown = const SuggestionCooldownStatus(
      canSend: true,
      remainingSeconds: 0,
      totalSeconds: 86400,
    ),
    this.createResult = const SuggestionCooldownStatus(
      canSend: false,
      remainingSeconds: 100,
      totalSeconds: 86400,
    ),
  }) : super(
          service: SupportService(ApiClient.create()),
          secureStorage: const FlutterSecureStorage(),
        );

  SuggestionCooldownStatus cooldown;
  SuggestionCooldownStatus createResult;
  Object? createError;
  String? lastDescription;

  @override
  Future<SuggestionCooldownStatus> getSuggestionCooldown() async => cooldown;

  @override
  Future<SuggestionCooldownStatus> createSuggestion({
    required String description,
  }) async {
    lastDescription = description;
    if (createError != null) throw createError!;
    return createResult;
  }
}

void main() {
  test('inicia en idle cuando no hay cooldown', () async {
    final repo = _FakeSupportRepository();
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const SuggestionServiceStarted());

    await expectLater(
      bloc.stream,
      emitsThrough(
        isA<SuggestionServiceState>().having(
          (s) => s.status,
          'status',
          SuggestionServiceStatus.idle,
        ),
      ),
    );
  });

  test('inicia en cooldown con el tiempo restante del servidor', () async {
    final repo = _FakeSupportRepository(
      cooldown: const SuggestionCooldownStatus(
        canSend: false,
        remainingSeconds: 120,
        totalSeconds: 86400,
      ),
    );
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const SuggestionServiceStarted());

    final state = await bloc.stream.firstWhere(
      (s) => s.status == SuggestionServiceStatus.cooldown,
    );
    expect(state.remainingSeconds, 120);
    expect(state.totalSeconds, 86400);
    expect(state.isCooldown, isTrue);
  });

  test('envía el texto limpio y entra en cooldown tras el éxito', () async {
    final repo = _FakeSupportRepository(
      createResult: const SuggestionCooldownStatus(
        canSend: false,
        remainingSeconds: 100,
        totalSeconds: 200,
      ),
    );
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const SuggestionServiceSubmitted('  Pintura  '));

    final state = await bloc.stream.firstWhere(
      (s) => s.status == SuggestionServiceStatus.cooldown,
    );
    expect(repo.lastDescription, 'Pintura');
    expect(state.remainingSeconds, 100);
    expect(state.totalSeconds, 200);
  });

  test('rechaza textos menores a 3 caracteres', () async {
    final repo = _FakeSupportRepository();
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const SuggestionServiceSubmitted(' ab '));

    final state = await bloc.stream.firstWhere(
      (s) => s.status == SuggestionServiceStatus.failure,
    );
    expect(
      state.errorMessage,
      SuggestionServiceBloc.invalidLengthMessage,
    );
    expect(repo.lastDescription, isNull);
  });

  test('el 429 del backend activa el cooldown con sus segundos', () async {
    final repo = _FakeSupportRepository()
      ..createError =
          const SuggestionCooldownException(remainingSeconds: 42);
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    bloc.add(const SuggestionServiceSubmitted('Jardinería'));

    final state = await bloc.stream.firstWhere(
      (s) => s.status == SuggestionServiceStatus.cooldown,
    );
    expect(state.remainingSeconds, 42);
    expect(state.totalSeconds, SuggestionServiceBloc.defaultCooldownSeconds);
  });

  test('errores de validación repetidos emiten un nuevo errorId', () async {
    final repo = _FakeSupportRepository();
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    final emitted = <SuggestionServiceState>[];
    final sub = bloc.stream.listen(emitted.add);

    bloc.add(const SuggestionServiceSubmitted('ab'));
    await Future<void>.delayed(Duration.zero);
    bloc.add(const SuggestionServiceSubmitted('ab'));
    await Future<void>.delayed(Duration.zero);

    await sub.cancel();

    final failures = emitted
        .where((s) => s.status == SuggestionServiceStatus.failure)
        .toList();
    expect(failures.length, 2);
    expect(
      failures[0].errorMessage,
      SuggestionServiceBloc.invalidLengthMessage,
    );
    expect(
      failures[1].errorMessage,
      SuggestionServiceBloc.invalidLengthMessage,
    );
    expect(failures[1].errorId, greaterThan(failures[0].errorId));
    expect(repo.lastDescription, isNull);
  });

  test('errores repetidos del servidor emiten un nuevo errorId', () async {
    final repo = _FakeSupportRepository()..createError = Exception('boom');
    final bloc = SuggestionServiceBloc(repository: repo);
    addTearDown(bloc.close);

    final emitted = <SuggestionServiceState>[];
    final sub = bloc.stream.listen(emitted.add);

    bloc.add(const SuggestionServiceSubmitted('Pintura'));
    await Future<void>.delayed(Duration.zero);
    bloc.add(const SuggestionServiceSubmitted('Pintura'));
    await Future<void>.delayed(Duration.zero);

    await sub.cancel();

    final failures = emitted
        .where((s) => s.status == SuggestionServiceStatus.failure)
        .toList();
    expect(failures.length, 2);
    expect(
      failures[0].errorMessage,
      SuggestionServiceBloc.submitErrorMessage,
    );
    expect(
      failures[1].errorMessage,
      SuggestionServiceBloc.submitErrorMessage,
    );
    expect(failures[1].errorId, greaterThan(failures[0].errorId));
    expect(repo.lastDescription, 'Pintura');
  });
}
