import 'package:flutter_test/flutter_test.dart';
import 'package:colabs_frontend/features/service_request/bloc/service_request_bloc.dart';
import 'package:colabs_frontend/features/service_request/bloc/service_request_event.dart';
import 'package:colabs_frontend/features/service_request/bloc/service_request_state.dart';
import 'package:colabs_frontend/features/service_request/data/service_request_repository.dart';
import 'package:colabs_frontend/features/service_request/models/proposal_model.dart';
import 'package:colabs_frontend/features/service_request/models/service_request_model.dart';

class FakeServiceRequestRepository implements ServiceRequestRepository {
  List<ServiceRequestModel> requests = const [];
  Map<String, List<ProposalModel>> proposalsByRequest = const {};
  Object? proposalsError;
  Object? rejectError;
  bool rejectCalled = false;

  @override
  Future<List<ServiceRequestModel>> getMyRequests() async => requests;

  @override
  Future<Set<String>> getRatedRequestIds() async => <String>{};

  @override
  Future<List<ProposalModel>> getProposals(String requestId) async {
    if (proposalsError != null) throw proposalsError!;
    return proposalsByRequest[requestId] ?? const [];
  }

  @override
  Future<void> rejectProposal(String proposalId) async {
    rejectCalled = true;
    if (rejectError != null) throw rejectError!;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ServiceRequestModel _request({String id = 'req-1', int proposalsCount = 1}) {
  return ServiceRequestModel.fromJson({
    'id': id,
    'status': 'pending',
    'direction': 'Av. Siempre Viva 123',
    'description': 'Arreglar puerta',
    'createdAt': '2026-05-10T10:00:00Z',
    'proposalsCount': proposalsCount,
    'occupation': {'id': 'occ-1', 'name': 'Carpintería'},
    'proposals': const [],
  });
}

ProposalModel _proposal({String id = 'prop-1', String requestId = 'req-1'}) {
  return ProposalModel.fromJson({
    'id': id,
    'serviceRequestId': requestId,
    'amount': 200,
    'status': 'pending',
    'profileColab': {
      'averageRating': 4.8,
      'user': {
        'id': 'user-1',
        'name': 'Carlos',
        'lastName': 'Pérez',
        'imageProfile': null,
      },
    },
  });
}

void main() {
  group('ServiceRequestBloc proposals', () {
    late FakeServiceRequestRepository repository;

    setUp(() {
      repository = FakeServiceRequestRepository();
    });

    test('carga propuestas por solicitud y guarda error por card', () async {
      repository.requests = [_request()];
      repository.proposalsError = Exception('fail');
      final bloc = ServiceRequestBloc(repository: repository);

      bloc.add(const MyRequestsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final state = bloc.state as ServiceRequestSuccess;
      expect(state.requests, hasLength(1));
      expect(state.loadingProposalRequestIds, isEmpty);
      expect(
        state.proposalErrorsByRequest['req-1'],
        'No se pudieron cargar las propuestas',
      );
      await bloc.close();
    });

    test('rechazar reporta error cuando falla la acción', () async {
      repository.requests = [_request()];
      repository.proposalsByRequest = {
        'req-1': [_proposal()],
      };
      final bloc = ServiceRequestBloc(repository: repository);
      bloc.add(const MyRequestsLoadRequested());
      await Future<void>.delayed(const Duration(milliseconds: 100));

      repository.rejectError = Exception('fail');
      final states = <ServiceRequestState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(
        const ProposalRejectRequested(proposalId: 'prop-1', requestId: 'req-1'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(repository.rejectCalled, isTrue);
      expect(
        states.whereType<ServiceRequestSuccess>().any(
              (s) => s.actionError == 'No se pudo enviar la propuesta',
            ),
        isTrue,
      );
      await bloc.close();
    });
  });
}
