import 'package:bloc_test/bloc_test.dart';
import 'package:colabs_frontend/core/constants/app_strings.dart';
import 'package:colabs_frontend/features/service_history/bloc/service_history_bloc.dart';
import 'package:colabs_frontend/features/service_history/data/service_history_repository.dart';
import 'package:colabs_frontend/features/service_history/models/service_history_grouping.dart';
import 'package:colabs_frontend/features/service_history/models/service_history_item.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeServiceHistoryRepository implements ServiceHistoryRepository {
  _FakeServiceHistoryRepository({this.items = const [], this.error});

  final List<ServiceHistoryItem> items;
  final Object? error;
  int calls = 0;

  @override
  Future<List<ServiceHistoryItem>> getHistory() async {
    calls++;
    final failure = error;
    if (failure != null) throw failure;
    return items;
  }
}

ServiceHistoryItem _item(String id, String date) => ServiceHistoryItem(
  id: id,
  status: ServiceHistoryStatus.completed,
  viewerRole: ServiceHistoryViewerRole.demandante,
  cancelledBy: null,
  occupation: const ServiceHistoryOccupation(
    id: 'o-1',
    name: 'Electricidad',
    image: '',
  ),
  direction: 'dir',
  description: 'desc',
  finalPrice: 10,
  historyDate: DateTime.parse(date).toUtc(),
);

void main() {
  group('ServiceHistoryBloc', () {
    final items = [
      _item('a', '2026-01-24T23:30:00Z'),
      _item('b', '2026-01-25T00:10:00Z'),
    ];

    blocTest<ServiceHistoryBloc, ServiceHistoryState>(
      'emite Loading y Loaded agrupado al pedir el historial',
      build: () => ServiceHistoryBloc(
        repository: _FakeServiceHistoryRepository(items: items),
      ),
      act: (bloc) => bloc.add(const ServiceHistoryRequested()),
      expect: () => [
        const ServiceHistoryLoading(),
        ServiceHistoryLoaded(groupServiceHistoryByUtcDay(items)),
      ],
      verify: (bloc) {
        expect(bloc.state, isA<ServiceHistoryLoaded>());
      },
    );

    blocTest<ServiceHistoryBloc, ServiceHistoryState>(
      'emite Loaded vacío cuando el repositorio no devuelve elementos',
      build: () =>
          ServiceHistoryBloc(repository: _FakeServiceHistoryRepository()),
      act: (bloc) => bloc.add(const ServiceHistoryRequested()),
      expect: () => [
        const ServiceHistoryLoading(),
        const ServiceHistoryLoaded([]),
      ],
    );

    blocTest<ServiceHistoryBloc, ServiceHistoryState>(
      'emite Failure con el mensaje de error cuando el repositorio falla',
      build: () => ServiceHistoryBloc(
        repository: _FakeServiceHistoryRepository(error: Exception('boom')),
      ),
      act: (bloc) => bloc.add(const ServiceHistoryRequested()),
      expect: () => [
        const ServiceHistoryLoading(),
        const ServiceHistoryFailure(AppStrings.serviceHistoryLoadError),
      ],
    );

    blocTest<ServiceHistoryBloc, ServiceHistoryState>(
      'refresh vuelve a pedir los datos al repositorio',
      build: () {
        final repository = _FakeServiceHistoryRepository(items: items);
        return ServiceHistoryBloc(repository: repository);
      },
      seed: () => ServiceHistoryLoaded(groupServiceHistoryByUtcDay(const [])),
      act: (bloc) => bloc.add(const ServiceHistoryRefreshed()),
      expect: () => [
        const ServiceHistoryLoading(),
        ServiceHistoryLoaded(groupServiceHistoryByUtcDay(items)),
      ],
    );

    test('refresh incrementa las llamadas al repositorio', () async {
      final repository = _FakeServiceHistoryRepository(items: items);
      final bloc = ServiceHistoryBloc(repository: repository);
      addTearDown(bloc.close);

      bloc.add(const ServiceHistoryRequested());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      bloc.add(const ServiceHistoryRefreshed());
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(repository.calls, 2);
      expect(bloc.state, isA<ServiceHistoryLoaded>());
    });
  });
}
