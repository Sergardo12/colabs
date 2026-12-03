import 'package:equatable/equatable.dart';

abstract class AvailabilityEvent extends Equatable {
  const AvailabilityEvent();

  @override
  List<Object?> get props => [];
}

class AvailabilityRestoreRequested extends AvailabilityEvent {
  const AvailabilityRestoreRequested();
}

class AvailabilityToggleRequested extends AvailabilityEvent {
  final bool online;

  const AvailabilityToggleRequested(this.online);

  @override
  List<Object?> get props => [online];
}

class AvailabilityHeartbeatTicked extends AvailabilityEvent {
  const AvailabilityHeartbeatTicked();
}

class AvailabilityResumeRequested extends AvailabilityEvent {
  const AvailabilityResumeRequested();
}

class AvailabilityPauseRequested extends AvailabilityEvent {
  const AvailabilityPauseRequested();
}

class AvailabilityCleared extends AvailabilityEvent {
  const AvailabilityCleared();
}
