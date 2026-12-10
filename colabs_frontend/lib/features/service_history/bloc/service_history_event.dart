part of 'service_history_bloc.dart';

sealed class ServiceHistoryEvent {
  const ServiceHistoryEvent();
}

final class ServiceHistoryRequested extends ServiceHistoryEvent {
  const ServiceHistoryRequested();
}

final class ServiceHistoryRefreshed extends ServiceHistoryEvent {
  const ServiceHistoryRefreshed();
}
