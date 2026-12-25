import 'package:equatable/equatable.dart';

abstract class PopularOccupationsEvent extends Equatable {
  const PopularOccupationsEvent();

  @override
  List<Object?> get props => [];
}

class PopularOccupationsRequested extends PopularOccupationsEvent {
  const PopularOccupationsRequested();
}
