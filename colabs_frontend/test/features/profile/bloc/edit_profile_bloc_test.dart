import 'package:bloc_test/bloc_test.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:colabs_frontend/features/profile/bloc/edit_profile_bloc.dart';
import 'package:colabs_frontend/features/profile/bloc/edit_profile_event.dart';
import 'package:colabs_frontend/features/profile/bloc/edit_profile_state.dart';
import 'package:colabs_frontend/features/profile/data/profile_repository.dart';
import 'package:colabs_frontend/features/profile/data/profile_service.dart';
import 'package:colabs_frontend/features/profile/models/occupation_model.dart';
import 'package:colabs_frontend/features/profile/models/profile_model.dart';

class _FakeProfileRepository extends ProfileRepository {
  _FakeProfileRepository({required this.result, this.occupations = const []})
      : super(
          profileService: ProfileService(Dio()),
          secureStorage: const FlutterSecureStorage(),
        );

  final ({UserProfileModel user, ColabProfileModel? colab}) result;
  final List<OccupationItem> occupations;
  Object? loadError;

  Map<String, dynamic>? lastUserUpdate;
  Map<String, dynamic>? lastColabUpdate;
  Object? updateError;
  int updateUserCalls = 0;
  int updateColabCalls = 0;

  @override
  Future<({UserProfileModel user, ColabProfileModel? colab})> getMyProfile() async {
    if (loadError != null) throw loadError!;
    return result;
  }

  @override
  Future<List<OccupationItem>> getOccupations() async => occupations;

  @override
  Future<void> updateUserProfile({
    required String name,
    required String lastName,
    required String phoneNumber,
    String? dateBirth,
    String? gender,
  }) async {
    updateUserCalls++;
    if (updateError != null) throw updateError!;
    lastUserUpdate = {
      'name': name,
      'lastName': lastName,
      'phoneNumber': phoneNumber,
      'dateBirth': dateBirth,
      'gender': gender,
    };
  }

  @override
  Future<void> updateColabProfile({
    required String description,
    required String experience,
    required List<String> occupationIds,
    String? certifications,
  }) async {
    updateColabCalls++;
    lastColabUpdate = {
      'description': description,
      'experience': experience,
      'occupationIds': occupationIds,
      'certifications': certifications,
    };
  }
}

DioException _dioError(int status) => DioException(
      requestOptions: RequestOptions(path: '/profile-colab/me'),
      response: Response(
        requestOptions: RequestOptions(path: '/profile-colab/me'),
        statusCode: status,
      ),
      type: DioExceptionType.badResponse,
    );

DioException _dioValidationError(List<String> errors) => DioException(
      requestOptions: RequestOptions(path: '/users/profile'),
      response: Response(
        requestOptions: RequestOptions(path: '/users/profile'),
        statusCode: 400,
        data: {
          'statusCode': 400,
          'message': 'Error de validación',
          'errors': errors,
        },
      ),
      type: DioExceptionType.badResponse,
    );

void main() {
  const user = UserProfileModel(
    id: 'u1',
    email: 'a@a.com',
    name: 'Ana',
    lastName: 'Lopez',
    phoneNumber: '999999999',
    registrationDate: '2026-01-01',
  );

  const colab = ColabProfileModel(
    id: 'c1',
    description: 'Plomeria',
    experience: '3 años',
    verificationStatus: 'pending',
    occupations: [OccupationModel(id: 'o1', name: 'Plomeria')],
  );

  const occupations = [OccupationItem(id: 'o1', name: 'Plomeria')];

  group('EditProfileBloc', () {
    late _FakeProfileRepository demandanteRepo;
    late _FakeProfileRepository colabRepo;

    setUp(() {
      demandanteRepo = _FakeProfileRepository(result: (user: user, colab: null));
      colabRepo = _FakeProfileRepository(
        result: (user: user, colab: colab),
        occupations: occupations,
      );
    });

    blocTest<EditProfileBloc, EditProfileState>(
      'demandante carga perfil sin colab',
      build: () => EditProfileBloc(profileRepository: demandanteRepo),
      act: (bloc) => bloc.add(const EditProfileLoadRequested()),
      expect: () => [
        EditProfileLoading(),
        const EditProfileLoaded(user: user, colab: null, availableOccupations: []),
      ],
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'demandante guarda solo usuario',
      build: () => EditProfileBloc(profileRepository: demandanteRepo),
      seed: () => const EditProfileLoaded(user: user, colab: null, availableOccupations: []),
      act: (bloc) => bloc.add(const EditProfileSubmitted(
        name: 'Ana',
        lastName: 'Lopez',
        phoneNumber: '999999999',
        dateBirth: null,
        gender: null,
      )),
      expect: () => [EditProfileSubmitting(), EditProfileSuccess()],
      verify: (_) {
        expect(demandanteRepo.updateUserCalls, 1);
        expect(demandanteRepo.updateColabCalls, 0);
        expect(demandanteRepo.lastUserUpdate?['dateBirth'], isNull);
        expect(demandanteRepo.lastUserUpdate?['gender'], isNull);
      },
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'colaborador carga perfil y ocupaciones',
      build: () => EditProfileBloc(profileRepository: colabRepo),
      act: (bloc) => bloc.add(const EditProfileLoadRequested()),
      expect: () => [
        EditProfileLoading(),
        const EditProfileLoaded(user: user, colab: colab, availableOccupations: occupations),
      ],
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'colaborador guarda usuario y perfil colab',
      build: () => EditProfileBloc(profileRepository: colabRepo),
      seed: () => const EditProfileLoaded(user: user, colab: colab, availableOccupations: occupations),
      act: (bloc) => bloc.add(const EditProfileSubmitted(
        name: 'Ana',
        lastName: 'Lopez',
        phoneNumber: '999999999',
        description: 'Plomeria',
        experience: '3 años',
        occupationIds: ['o1'],
      )),
      expect: () => [EditProfileSubmitting(), EditProfileSuccess()],
      verify: (_) {
        expect(colabRepo.updateUserCalls, 1);
        expect(colabRepo.updateColabCalls, 1);
        expect(colabRepo.lastColabUpdate?['occupationIds'], ['o1']);
      },
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'error de carga distinto de 404 se muestra como error',
      build: () {
        final repo = _FakeProfileRepository(result: (user: user, colab: null));
        repo.loadError = _dioError(500);
        return EditProfileBloc(profileRepository: repo);
      },
      act: (bloc) => bloc.add(const EditProfileLoadRequested()),
      expect: () => [
        EditProfileLoading(),
        const EditProfileError(message: 'Error al cargar el perfil'),
      ],
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'error de validación del backend conserva el formulario y muestra errors',
      build: () {
        final repo = _FakeProfileRepository(result: (user: user, colab: null));
        repo.updateError = _dioValidationError([
          'dateBirth must be a valid ISO 8601 date string',
        ]);
        return EditProfileBloc(profileRepository: repo);
      },
      seed: () => const EditProfileLoaded(
        user: user,
        colab: null,
        availableOccupations: [],
      ),
      act: (bloc) => bloc.add(const EditProfileSubmitted(
        name: 'Ana',
        lastName: 'Lopez',
        phoneNumber: '999999999',
        dateBirth: '15/05/1998',
        gender: 'female',
      )),
      expect: () => [
        EditProfileSubmitting(),
        const EditProfileSubmitFailure(
          loaded: EditProfileLoaded(
            user: user,
            colab: null,
            availableOccupations: [],
          ),
          message: 'dateBirth must be a valid ISO 8601 date string',
        ),
      ],
    );

    blocTest<EditProfileBloc, EditProfileState>(
      'error sin cuerpo del backend usa mensaje genérico',
      build: () {
        final repo = _FakeProfileRepository(result: (user: user, colab: null));
        repo.updateError = _dioError(500);
        return EditProfileBloc(profileRepository: repo);
      },
      seed: () => const EditProfileLoaded(
        user: user,
        colab: null,
        availableOccupations: [],
      ),
      act: (bloc) => bloc.add(const EditProfileSubmitted(
        name: 'Ana',
        lastName: 'Lopez',
        phoneNumber: '999999999',
      )),
      expect: () => [
        EditProfileSubmitting(),
        const EditProfileSubmitFailure(
          loaded: EditProfileLoaded(
            user: user,
            colab: null,
            availableOccupations: [],
          ),
          message: 'Error al actualizar el perfil. Intenta de nuevo',
        ),
      ],
    );
  });
}
