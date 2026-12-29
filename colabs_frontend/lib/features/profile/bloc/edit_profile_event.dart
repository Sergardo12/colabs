import 'package:equatable/equatable.dart';

abstract class EditProfileEvent extends Equatable {
  const EditProfileEvent();

  @override
  List<Object?> get props => [];
}

class EditProfileLoadRequested extends EditProfileEvent {
  const EditProfileLoadRequested();
}

class EditProfileSubmitted extends EditProfileEvent {
  final String name;
  final String lastName;
  final String phoneNumber;
  final String? dateBirth;
  final String? gender;
  final String? description;
  final String? experience;
  final String? certifications;
  final List<String> occupationIds;

  const EditProfileSubmitted({
    required this.name,
    required this.lastName,
    required this.phoneNumber,
    this.dateBirth,
    this.gender,
    this.description,
    this.experience,
    this.certifications,
    this.occupationIds = const [],
  });

  @override
  List<Object?> get props => [
        name,
        lastName,
        phoneNumber,
        dateBirth,
        gender,
        description,
        experience,
        certifications,
        occupationIds,
      ];
}
