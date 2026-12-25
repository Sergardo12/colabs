import 'package:equatable/equatable.dart';
import '../../profile/models/occupation_model.dart';

abstract class PopularOccupationsState extends Equatable {
  const PopularOccupationsState();

  @override
  List<Object?> get props => [];
}

class PopularOccupationsInitial extends PopularOccupationsState {
  const PopularOccupationsInitial();
}

class PopularOccupationsLoading extends PopularOccupationsState {
  const PopularOccupationsLoading();
}

class PopularOccupationsSuccess extends PopularOccupationsState {
  final List<OccupationItem> occupations;

  const PopularOccupationsSuccess(this.occupations);

  @override
  List<Object?> get props => [occupations];
}

class PopularOccupationsError extends PopularOccupationsState {
  final String message;

  const PopularOccupationsError(this.message);

  @override
  List<Object?> get props => [message];
}
