import 'package:equatable/equatable.dart';
import '../models/profile_model.dart';
import '../models/occupation_model.dart';

abstract class EditProfileState extends Equatable {
  const EditProfileState();

  @override
  List<Object?> get props => [];
}

class EditProfileInitial extends EditProfileState {}

class EditProfileLoading extends EditProfileState {}

class EditProfileLoaded extends EditProfileState {
  final UserProfileModel user;
  final ColabProfileModel? colab;
  final List<OccupationItem> availableOccupations;

  const EditProfileLoaded({
    required this.user,
    this.colab,
    required this.availableOccupations,
  });

  bool get isColab => colab != null;

  @override
  List<Object?> get props => [user, colab, availableOccupations];
}

class EditProfileSubmitting extends EditProfileState {}

class EditProfileSubmitFailure extends EditProfileState {
  final EditProfileLoaded loaded;
  final String message;

  const EditProfileSubmitFailure({
    required this.loaded,
    required this.message,
  });

  @override
  List<Object?> get props => [loaded, message];
}

class EditProfileSuccess extends EditProfileState {}

class EditProfileError extends EditProfileState {
  final String message;

  const EditProfileError({required this.message});

  @override
  List<Object?> get props => [message];
}
