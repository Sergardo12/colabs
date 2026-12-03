import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/services/location_service.dart';
import '../data/availability_repository.dart';
import 'availability_event.dart';
import 'availability_state.dart';

class AvailabilityBloc extends Bloc<AvailabilityEvent, AvailabilityState> {
  final AvailabilityRepository _repository;
  final LocationService _locationService;

  static const Duration heartbeatInterval = Duration(seconds: 45);
  static const Duration locationTimeout = Duration(seconds: 15);

  Timer? _timer;
  LocationPoint? _lastPoint;
  bool _wantsOnline = false;

  bool get heartbeatActive => _timer?.isActive ?? false;

  AvailabilityBloc({required this._repository, required this._locationService})
    : super(const AvailabilityState()) {
    on<AvailabilityEvent>(_onEvent, transformer: sequential());
  }

  @override
  void add(AvailabilityEvent event) {
    if (event is AvailabilityToggleRequested && !event.online) {
      _wantsOnline = false;
    }
    if (event is AvailabilityPauseRequested || event is AvailabilityCleared) {
      _wantsOnline = false;
    }
    super.add(event);
  }

  @override
  Future<void> close() {
    _cancelTimer();
    return super.close();
  }

  Future<void> _onEvent(
    AvailabilityEvent event,
    Emitter<AvailabilityState> emit,
  ) async {
    if (event is AvailabilityRestoreRequested) {
      await _onRestore(emit);
    } else if (event is AvailabilityToggleRequested) {
      await _onToggle(event.online, emit);
    } else if (event is AvailabilityHeartbeatTicked) {
      await _onHeartbeat(emit);
    } else if (event is AvailabilityResumeRequested) {
      await _onResume(emit);
    } else if (event is AvailabilityPauseRequested) {
      _cancelTimer();
      _wantsOnline = false;
    } else if (event is AvailabilityCleared) {
      await _onCleared(emit);
    }
  }

  Future<void> _onRestore(Emitter<AvailabilityState> emit) async {
    if (state.isOnline || state.isUpdating || _timer?.isActive == true) {
      return;
    }

    final persisted = await _repository.isOnline();
    _wantsOnline = persisted;
    if (!persisted) {
      if (state.isOnline) emit(state.copyWith(isOnline: false));
      return;
    }
    await _activate(
      emit,
      accuracy: LocationAccuracy.high,
      fallback: _lastPoint,
    );
  }

  Future<void> _onToggle(bool online, Emitter<AvailabilityState> emit) async {
    if (online) {
      _wantsOnline = true;
      await _activate(
        emit,
        accuracy: LocationAccuracy.high,
        fallback: _lastPoint,
      );
      return;
    }
    _wantsOnline = false;
    await _deactivate(emit);
  }

  Future<void> _onHeartbeat(Emitter<AvailabilityState> emit) async {
    if (!state.isOnline || !_wantsOnline) return;

    final current = await _locationService.getCurrentPosition(
      accuracy: LocationAccuracy.medium,
      timeout: locationTimeout,
    );
    if (!_wantsOnline) return;

    final point = current ?? _lastPoint;
    if (point == null) {
      await _deactivate(
        emit,
        error:
            'No se pudo obtener tu ubicación. Activa tu disponibilidad '
            'nuevamente para reintentar.',
      );
      return;
    }

    try {
      await _repository.publishLocation(lat: point.lat, lng: point.lng);
    } catch (_) {
      await _deactivate(
        emit,
        error:
            'No se pudo actualizar tu ubicación. Intenta activar tu '
            'disponibilidad nuevamente.',
      );
      return;
    }

    if (!_wantsOnline) return;
    _lastPoint = point;
  }

  Future<void> _onResume(Emitter<AvailabilityState> emit) async {
    if (state.isUpdating || _timer?.isActive == true) {
      return;
    }

    final persisted = await _repository.isOnline();
    _wantsOnline = persisted;
    if (!persisted) {
      if (state.isOnline) emit(state.copyWith(isOnline: false));
      return;
    }
    // "Online" implica app abierta/en foreground: al volver se reactiva.
    await _activate(
      emit,
      accuracy: LocationAccuracy.high,
      fallback: _lastPoint,
    );
  }

  Future<void> _onCleared(Emitter<AvailabilityState> emit) async {
    _wantsOnline = false;
    _cancelTimer();
    _lastPoint = null;
    await _repository.setOnline(false);
    emit(const AvailabilityState());
  }

  Future<void> _activate(
    Emitter<AvailabilityState> emit, {
    required LocationAccuracy accuracy,
    required LocationPoint? fallback,
  }) async {
    emit(state.copyWith(isUpdating: true, clearError: true));

    final current = await _locationService.getCurrentPosition(
      accuracy: accuracy,
      timeout: locationTimeout,
    );
    if (!_wantsOnline) return;

    final point = current ?? fallback;
    if (point == null) {
      await _fail(
        emit,
        error:
            'Activa el permiso de ubicación para aparecer en solicitudes '
            'cercanas.',
      );
      return;
    }

    try {
      await _repository.publishLocation(lat: point.lat, lng: point.lng);
    } catch (_) {
      await _fail(
        emit,
        error: 'No se pudo activar tu disponibilidad. Inténtalo de nuevo.',
      );
      return;
    }

    if (!_wantsOnline) return;
    _lastPoint = point;
    await _repository.setOnline(true);
    _startTimer();
    emit(const AvailabilityState(isOnline: true));
  }

  Future<void> _fail(
    Emitter<AvailabilityState> emit, {
    required String error,
  }) async {
    _wantsOnline = false;
    _cancelTimer();
    await _repository.setOnline(false);
    emit(AvailabilityState(error: error));
  }

  Future<void> _deactivate(
    Emitter<AvailabilityState> emit, {
    String? error,
  }) async {
    _cancelTimer();
    try {
      await _repository.deactivate();
    } catch (_) {
      // La desactivación local manda aunque falle la red.
    }
    await _repository.setOnline(false);
    emit(AvailabilityState(isOnline: false, isUpdating: false, error: error));
  }

  void _startTimer() {
    _cancelTimer();
    _timer = Timer.periodic(
      heartbeatInterval,
      (_) => add(const AvailabilityHeartbeatTicked()),
    );
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
  }
}
