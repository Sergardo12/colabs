import 'package:flutter_bloc/flutter_bloc.dart';
import '../../profile/data/become_colab_repository.dart';
import '../../profile/models/occupation_model.dart';
import 'popular_occupations_event.dart';
import 'popular_occupations_state.dart';

class PopularOccupationsBloc
    extends Bloc<PopularOccupationsEvent, PopularOccupationsState> {
  final BecomeColabRepository _repository;

  static const List<String> _preferredOrder = [
    'Electricidad',
    'Carpintería',
    'Gasfitería',
    'Repostería',
    'Jardinería',
    'Pintura',
  ];

  PopularOccupationsBloc({required BecomeColabRepository repository})
      : _repository = repository,
        super(const PopularOccupationsInitial()) {
    on<PopularOccupationsRequested>(_onRequested);
  }

  Future<void> _onRequested(
    PopularOccupationsRequested event,
    Emitter<PopularOccupationsState> emit,
  ) async {
    emit(const PopularOccupationsLoading());
    try {
      final occupations = await _repository.getOccupations();
      emit(PopularOccupationsSuccess(_sortOccupations(occupations)));
    } catch (_) {
      emit(const PopularOccupationsError(
        'No se pudieron cargar las especialidades',
      ));
    }
  }

  static List<OccupationItem> _sortOccupations(List<OccupationItem> items) {
    final normalizedPreferred = {
      for (var i = 0; i < _preferredOrder.length; i++)
        _normalize(_preferredOrder[i]): i,
    };

    final sorted = List<OccupationItem>.from(items);
    sorted.sort((a, b) {
      final aIndex = normalizedPreferred[_normalize(a.name)];
      final bIndex = normalizedPreferred[_normalize(b.name)];
      if (aIndex != null && bIndex != null) return aIndex.compareTo(bIndex);
      if (aIndex != null) return -1;
      if (bIndex != null) return 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return sorted;
  }

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .trim();
  }
}
