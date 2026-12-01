import 'package:equatable/equatable.dart';

class AvailabilityState extends Equatable {
  final bool isOnline;
  final bool isUpdating;
  final String? error;

  const AvailabilityState({
    this.isOnline = false,
    this.isUpdating = false,
    this.error,
  });

  AvailabilityState copyWith({
    bool? isOnline,
    bool? isUpdating,
    String? error,
    bool clearError = false,
  }) {
    return AvailabilityState(
      isOnline: isOnline ?? this.isOnline,
      isUpdating: isUpdating ?? this.isUpdating,
      error: clearError ? null : error ?? this.error,
    );
  }

  @override
  List<Object?> get props => [isOnline, isUpdating, error];
}
