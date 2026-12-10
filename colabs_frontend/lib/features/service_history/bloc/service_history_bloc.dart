import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_strings.dart';
import '../data/service_history_repository.dart';
import '../models/service_history_grouping.dart';

part 'service_history_event.dart';
part 'service_history_state.dart';

class ServiceHistoryBloc
    extends Bloc<ServiceHistoryEvent, ServiceHistoryState> {
  final ServiceHistoryRepository _repository;

  ServiceHistoryBloc({required this._repository})
    : super(const ServiceHistoryInitial()) {
    on<ServiceHistoryRequested>(_onRequested, transformer: restartable());
    on<ServiceHistoryRefreshed>(_onRequested, transformer: restartable());
  }

  Future<void> _onRequested(
    ServiceHistoryEvent event,
    Emitter<ServiceHistoryState> emit,
  ) async {
    emit(const ServiceHistoryLoading());
    try {
      final items = await _repository.getHistory();
      emit(ServiceHistoryLoaded(groupServiceHistoryByUtcDay(items)));
    } catch (_) {
      emit(const ServiceHistoryFailure(AppStrings.serviceHistoryLoadError));
    }
  }
}
