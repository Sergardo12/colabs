import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:colabs_frontend/features/profile/bloc/profile_bloc.dart';
import 'package:colabs_frontend/features/profile/bloc/profile_state.dart';
import 'package:colabs_frontend/features/profile/data/profile_repository.dart';
import 'package:colabs_frontend/features/profile/data/profile_service.dart';
import 'package:colabs_frontend/features/profile/models/profile_model.dart';
import 'package:colabs_frontend/features/profile/pages/profile_page.dart';

class _FakeProfileBloc extends ProfileBloc {
  _FakeProfileBloc(ProfileState state)
      : super(
          profileRepository: ProfileRepository(
            profileService: ProfileService(Dio()),
            secureStorage: const FlutterSecureStorage(),
          ),
        ) {
    emit(state);
  }
}

UserProfileModel _user({String? dateBirth, String? gender}) {
  return UserProfileModel(
    id: 'user-1',
    email: 'valdezjuancho@gmail.com',
    name: 'Juan',
    lastName: 'Valdez Lopez',
    phoneNumber: '987654321',
    dateBirth: dateBirth,
    gender: gender,
    registrationDate: '2026-11-16T03:12:05.181Z',
  );
}

ColabProfileModel _colab() {
  return const ColabProfileModel(
    id: 'colab-1',
    description: 'Descripción',
    experience: 'Experiencia',
    verificationStatus: 'verified',
    occupations: [],
  );
}

void main() {
  testWidgets('demandante ve fecha de nacimiento y género en Mi perfil', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ProfileBloc>.value(
          value: _FakeProfileBloc(
            ProfileSuccess(
              user: _user(dateBirth: '1998-05-15', gender: 'male'),
            ),
          ),
          child: const ProfilePage(),
        ),
      ),
    );

    expect(find.text('Fecha de nacimiento'), findsOneWidget);
    expect(find.text('15/5/1998'), findsOneWidget);
    expect(find.text('Género'), findsOneWidget);
    expect(find.text('Masculino'), findsOneWidget);
    expect(find.text('Perfil de colaborador'), findsNothing);
  });

  testWidgets('demandante sin fecha ni género muestra valores no especificados', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ProfileBloc>.value(
          value: _FakeProfileBloc(ProfileSuccess(user: _user())),
          child: const ProfilePage(),
        ),
      ),
    );

    expect(find.text('Fecha de nacimiento'), findsOneWidget);
    expect(find.text('No especificada'), findsOneWidget);
    expect(find.text('Género'), findsOneWidget);
    expect(find.text('No especificado'), findsOneWidget);
  });

  testWidgets('colaborador no ve fecha de nacimiento ni género', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<ProfileBloc>.value(
          value: _FakeProfileBloc(
            ProfileSuccess(
              user: _user(dateBirth: '1998-05-15', gender: 'male'),
              colab: _colab(),
            ),
          ),
          child: const ProfilePage(),
        ),
      ),
    );

    expect(find.text('Perfil de colaborador'), findsOneWidget);
    expect(find.text('Fecha de nacimiento'), findsNothing);
    expect(find.text('Género'), findsNothing);
  });
}
