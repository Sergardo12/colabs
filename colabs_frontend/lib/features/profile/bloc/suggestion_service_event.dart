import 'package:equatable/equatable.dart';

sealed class SuggestionServiceEvent extends Equatable {
  const SuggestionServiceEvent();

  @override
  List<Object?> get props => [];
}

final class SuggestionServiceStarted extends SuggestionServiceEvent {
  const SuggestionServiceStarted();
}

final class SuggestionServiceSubmitted extends SuggestionServiceEvent {
  final String description;

  const SuggestionServiceSubmitted(this.description);

  @override
  List<Object?> get props => [description];
}

final class SuggestionCooldownTick extends SuggestionServiceEvent {
  const SuggestionCooldownTick();
}

final class SuggestionServiceResumed extends SuggestionServiceEvent {
  const SuggestionServiceResumed();
}
