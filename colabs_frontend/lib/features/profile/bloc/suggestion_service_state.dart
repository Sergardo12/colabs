import 'package:equatable/equatable.dart';

enum SuggestionServiceStatus {
  initial,
  loading,
  idle,
  sending,
  sent,
  cooldown,
  failure,
}

class SuggestionServiceState extends Equatable {
  final SuggestionServiceStatus status;
  final int remainingSeconds;
  final int totalSeconds;
  final DateTime? cooldownEndsAt;
  final String? errorMessage;
  final int errorId;

  const SuggestionServiceState({
    this.status = SuggestionServiceStatus.initial,
    this.remainingSeconds = 0,
    this.totalSeconds = 86400,
    this.cooldownEndsAt,
    this.errorMessage,
    this.errorId = 0,
  });

  bool get isCooldown =>
      status == SuggestionServiceStatus.cooldown && remainingSeconds > 0;

  bool get isSending => status == SuggestionServiceStatus.sending;

  bool get canSubmit =>
      status != SuggestionServiceStatus.loading &&
      status != SuggestionServiceStatus.sending &&
      status != SuggestionServiceStatus.sent &&
      !isCooldown;

  double get cooldownProgress {
    if (totalSeconds <= 0) return 0;
    return (remainingSeconds / totalSeconds).clamp(0.0, 1.0);
  }

  SuggestionServiceState copyWith({
    SuggestionServiceStatus? status,
    int? remainingSeconds,
    int? totalSeconds,
    DateTime? cooldownEndsAt,
    bool clearCooldownEndsAt = false,
    String? errorMessage,
    bool clearError = false,
    int? errorId,
  }) {
    return SuggestionServiceState(
      status: status ?? this.status,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      cooldownEndsAt: clearCooldownEndsAt
          ? null
          : cooldownEndsAt ?? this.cooldownEndsAt,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
      errorId: errorId ?? this.errorId,
    );
  }

  @override
  List<Object?> get props => [
        status,
        remainingSeconds,
        totalSeconds,
        cooldownEndsAt,
        errorMessage,
        errorId,
      ];
}
