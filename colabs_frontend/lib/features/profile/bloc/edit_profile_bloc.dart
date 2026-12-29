import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/profile_repository.dart';
import '../models/occupation_model.dart';
import 'edit_profile_event.dart';
import 'edit_profile_state.dart';

class EditProfileBloc extends Bloc<EditProfileEvent, EditProfileState> {
  final ProfileRepository profileRepository;
  EditProfileLoaded? _lastLoaded;

  EditProfileBloc({required this.profileRepository})
      : super(EditProfileInitial()) {
    on<EditProfileLoadRequested>(_onLoadRequested);
    on<EditProfileSubmitted>(_onSubmitted);
  }

  Future<void> _onLoadRequested(
    EditProfileLoadRequested event,
    Emitter<EditProfileState> emit,
  ) async {
    emit(EditProfileLoading());
    try {
      final result = await profileRepository.getMyProfile();
      final occupations = result.colab != null
          ? await profileRepository.getOccupations()
          : const <OccupationItem>[];

      final loaded = EditProfileLoaded(
        user: result.user,
        colab: result.colab,
        availableOccupations: occupations,
      );
      _lastLoaded = loaded;
      emit(loaded);
    } catch (_) {
      emit(const EditProfileError(
        message: 'Error al cargar el perfil',
      ));
    }
  }

  Future<void> _onSubmitted(
    EditProfileSubmitted event,
    Emitter<EditProfileState> emit,
  ) async {
    final loaded = state is EditProfileLoaded
        ? state as EditProfileLoaded
        : _lastLoaded;
    if (loaded != null) _lastLoaded = loaded;

    emit(EditProfileSubmitting());
    try {
      await profileRepository.updateUserProfile(
        name:        event.name,
        lastName:    event.lastName,
        phoneNumber: event.phoneNumber,
        dateBirth:   event.dateBirth,
        gender:      event.gender,
      );

      if (event.description != null && event.experience != null) {
        await profileRepository.updateColabProfile(
          description:    event.description!,
          experience:     event.experience!,
          occupationIds:  event.occupationIds,
          certifications: event.certifications,
        );
      }

      emit(EditProfileSuccess());
    } catch (e) {
      final message = _extractErrorMessage(e);
      if (loaded != null) {
        emit(EditProfileSubmitFailure(loaded: loaded, message: message));
      } else {
        emit(EditProfileError(message: message));
      }
    }
  }

  String _extractErrorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final errors = data['errors'];
        if (errors is List && errors.isNotEmpty) {
          return errors.map((e) => e.toString()).join('\n');
        }
        final message = data['message'];
        if (message is String && message.isNotEmpty) return message;
      }
    }
    return 'Error al actualizar el perfil. Intenta de nuevo';
  }
}
