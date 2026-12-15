import 'package:equatable/equatable.dart';

class SuggestionCooldownStatus extends Equatable {
  final bool canSend;
  final int remainingSeconds;
  final int totalSeconds;

  const SuggestionCooldownStatus({
    required this.canSend,
    required this.remainingSeconds,
    required this.totalSeconds,
  });

  factory SuggestionCooldownStatus.fromJson(Map<String, dynamic> json) {
    final remainingSeconds = (json['remainingSeconds'] as num?)?.toInt() ?? 0;
    final totalSeconds = (json['totalSeconds'] as num?)?.toInt() ?? 86400;

    return SuggestionCooldownStatus(
      canSend: (json['canSend'] as bool?) ?? remainingSeconds <= 0,
      remainingSeconds: remainingSeconds,
      totalSeconds: totalSeconds,
    );
  }

  @override
  List<Object?> get props => [canSend, remainingSeconds, totalSeconds];
}
