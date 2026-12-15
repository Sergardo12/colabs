import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/support_repository.dart';
import '../models/suggestion_cooldown_status.dart';
import 'suggestion_service_event.dart';
import 'suggestion_service_state.dart';

class SuggestionServiceBloc
    extends Bloc<SuggestionServiceEvent, SuggestionServiceState> {
  static const int minDescriptionLength = 3;
  static const int maxDescriptionLength = 500;
  static const int defaultCooldownSeconds = 86400;

  static const String invalidLengthMessage =
      'La sugerencia debe tener entre 3 y 500 caracteres';
  static const String submitErrorMessage =
      'Error al enviar. Intenta de nuevo';
  static const String cooldownStatusErrorMessage =
      'No se pudo consultar el estado del envío';

  final SupportRepository _repository;

  Timer? _timer;
  DateTime? _cooldownEndsAt;

  SuggestionServiceBloc({required this._repository})
      : super(const SuggestionServiceState()) {
    on<SuggestionServiceStarted>(_onStarted);
    on<SuggestionServiceSubmitted>(_onSubmitted);
    on<SuggestionCooldownTick>(_onTick);
    on<SuggestionServiceResumed>(_onResumed);
  }

  Future<void> _onStarted(
    SuggestionServiceStarted event,
    Emitter<SuggestionServiceState> emit,
  ) async {
    _stopCooldown();
    emit(
      state.copyWith(
        status: SuggestionServiceStatus.loading,
        remainingSeconds: 0,
        clearCooldownEndsAt: true,
        clearError: true,
      ),
    );

    try {
      final status = await _repository.getSuggestionCooldown();
      _applyCooldownStatus(emit, status);
    } catch (_) {
      emit(
        state.copyWith(
          status: SuggestionServiceStatus.failure,
          errorMessage: cooldownStatusErrorMessage,
        ),
      );
    }
  }

  Future<void> _onSubmitted(
    SuggestionServiceSubmitted event,
    Emitter<SuggestionServiceState> emit,
  ) async {
    if (!state.canSubmit) return;

    final description = event.description.trim();
    if (description.length < minDescriptionLength ||
        description.length > maxDescriptionLength) {
      emit(
        state.copyWith(
          status: SuggestionServiceStatus.failure,
          errorMessage: invalidLengthMessage,
          errorId: state.errorId + 1,
        ),
      );
      return;
    }

    _stopCooldown();
    emit(
      state.copyWith(
        status: SuggestionServiceStatus.sending,
        clearCooldownEndsAt: true,
        clearError: true,
      ),
    );

    try {
      final status = await _repository.createSuggestion(
        description: description,
      );

      emit(
        state.copyWith(
          status: SuggestionServiceStatus.sent,
          remainingSeconds: 0,
          totalSeconds: status.totalSeconds,
          clearCooldownEndsAt: true,
          clearError: true,
        ),
      );

      _applyCooldownStatus(emit, status);
    } on SuggestionCooldownException catch (e) {
      _startCooldown(emit, e.remainingSeconds, state.totalSeconds);
    } catch (_) {
      emit(
        state.copyWith(
          status: SuggestionServiceStatus.failure,
          errorMessage: submitErrorMessage,
          errorId: state.errorId + 1,
        ),
      );
    }
  }

  void _onTick(
    SuggestionCooldownTick event,
    Emitter<SuggestionServiceState> emit,
  ) {
    if (state.status != SuggestionServiceStatus.cooldown) return;

    final endsAt = _cooldownEndsAt;
    if (endsAt == null) return;

    final remaining = (endsAt.difference(DateTime.now()).inMilliseconds / 1000)
        .ceil();
    if (remaining <= 0) {
      _stopCooldown();
      emit(
        state.copyWith(
          status: SuggestionServiceStatus.idle,
          remainingSeconds: 0,
          clearCooldownEndsAt: true,
          clearError: true,
        ),
      );
    } else if (remaining != state.remainingSeconds) {
      emit(state.copyWith(remainingSeconds: remaining));
    }
  }

  Future<void> _onResumed(
    SuggestionServiceResumed event,
    Emitter<SuggestionServiceState> emit,
  ) async {
    if (!state.canSubmit && !state.isCooldown) return;

    try {
      final status = await _repository.getSuggestionCooldown();
      _applyCooldownStatus(emit, status);
    } catch (_) {
      // Se conserva el estado local si la consulta falla.
    }
  }

  void _applyCooldownStatus(
    Emitter<SuggestionServiceState> emit,
    SuggestionCooldownStatus status,
  ) {
    if (status.remainingSeconds > 0) {
      _startCooldown(emit, status.remainingSeconds, status.totalSeconds);
      return;
    }

    _stopCooldown();
    emit(
      state.copyWith(
        status: SuggestionServiceStatus.idle,
        remainingSeconds: 0,
        totalSeconds: status.totalSeconds,
        clearCooldownEndsAt: true,
        clearError: true,
      ),
    );
  }

  void _startCooldown(
    Emitter<SuggestionServiceState> emit,
    int remainingSeconds,
    int totalSeconds,
  ) {
    _stopCooldown();

    final safeTotal = totalSeconds > 0 ? totalSeconds : defaultCooldownSeconds;
    final safeRemaining = remainingSeconds < 0 ? 0 : remainingSeconds;
    final endsAt = DateTime.now().add(Duration(seconds: safeRemaining));

    _cooldownEndsAt = endsAt;
    emit(
      state.copyWith(
        status: SuggestionServiceStatus.cooldown,
        remainingSeconds: safeRemaining,
        totalSeconds: safeTotal,
        cooldownEndsAt: endsAt,
        clearError: true,
      ),
    );

    if (safeRemaining <= 0) {
      _stopCooldown();
      emit(
        state.copyWith(
          status: SuggestionServiceStatus.idle,
          remainingSeconds: 0,
          clearCooldownEndsAt: true,
        ),
      );
      return;
    }

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => add(const SuggestionCooldownTick()),
    );
  }

  void _stopCooldown() {
    _timer?.cancel();
    _timer = null;
    _cooldownEndsAt = null;
  }

  @override
  Future<void> close() {
    _stopCooldown();
    return super.close();
  }
}
