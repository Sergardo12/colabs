import 'package:equatable/equatable.dart';
import '../models/proposal_model.dart';
import '../models/service_request_model.dart';

abstract class ServiceRequestState extends Equatable {
  const ServiceRequestState();
  @override
  List<Object?> get props => [];
}

class ServiceRequestInitial extends ServiceRequestState {}

class ServiceRequestLoading extends ServiceRequestState {}

class ServiceRequestSuccess extends ServiceRequestState {
  final List<ServiceRequestModel> requests;
  final Set<String> ratedIds;
  final Map<String, List<ProposalModel>> proposalsByRequest;
  final Set<String> loadingProposalRequestIds;
  final Map<String, String> proposalErrorsByRequest;
  final String? processingProposalId;
  final String? acceptedRequestId;
  final int acceptedNonce;
  final String? actionError;
  final int actionErrorNonce;

  const ServiceRequestSuccess({
    required this.requests,
    this.ratedIds = const {},
    this.proposalsByRequest = const {},
    this.loadingProposalRequestIds = const {},
    this.proposalErrorsByRequest = const {},
    this.processingProposalId,
    this.acceptedRequestId,
    this.acceptedNonce = 0,
    this.actionError,
    this.actionErrorNonce = 0,
  });

  ServiceRequestSuccess copyWith({
    List<ServiceRequestModel>? requests,
    Set<String>? ratedIds,
    Map<String, List<ProposalModel>>? proposalsByRequest,
    Set<String>? loadingProposalRequestIds,
    Map<String, String>? proposalErrorsByRequest,
    Object? processingProposalId = _unset,
    Object? acceptedRequestId = _unset,
    int? acceptedNonce,
    Object? actionError = _unset,
    int? actionErrorNonce,
  }) {
    return ServiceRequestSuccess(
      requests: requests ?? this.requests,
      ratedIds: ratedIds ?? this.ratedIds,
      proposalsByRequest: proposalsByRequest ?? this.proposalsByRequest,
      loadingProposalRequestIds:
          loadingProposalRequestIds ?? this.loadingProposalRequestIds,
      proposalErrorsByRequest:
          proposalErrorsByRequest ?? this.proposalErrorsByRequest,
      processingProposalId: identical(processingProposalId, _unset)
          ? this.processingProposalId
          : processingProposalId as String?,
      acceptedRequestId: identical(acceptedRequestId, _unset)
          ? this.acceptedRequestId
          : acceptedRequestId as String?,
      acceptedNonce: acceptedNonce ?? this.acceptedNonce,
      actionError: identical(actionError, _unset)
          ? this.actionError
          : actionError as String?,
      actionErrorNonce: actionErrorNonce ?? this.actionErrorNonce,
    );
  }

  @override
  List<Object?> get props => [
        requests,
        ratedIds,
        proposalsByRequest,
        loadingProposalRequestIds,
        proposalErrorsByRequest,
        processingProposalId,
        acceptedRequestId,
        acceptedNonce,
        actionError,
        actionErrorNonce,
      ];
}

const Object _unset = Object();

class ServiceRequestCreating extends ServiceRequestState {}

class ServiceRequestCreated extends ServiceRequestState {
  final ServiceRequestModel request;
  const ServiceRequestCreated({required this.request});
  @override
  List<Object?> get props => [request];
}

class ServiceRequestError extends ServiceRequestState {
  final String message;
  const ServiceRequestError({required this.message});
  @override
  List<Object?> get props => [message];
}

class NearbyRequestsLoading extends ServiceRequestState {}

class NearbyRequestsSuccess extends ServiceRequestState {
  final List<ServiceRequestModel> requests;
  const NearbyRequestsSuccess({required this.requests});
  @override
  List<Object?> get props => [requests];
}

class NearbyRequestsError extends ServiceRequestState {
  final String message;
  const NearbyRequestsError({required this.message});
  @override
  List<Object?> get props => [message];
}

class ProposalSending extends ServiceRequestState {}

class ProposalSent extends ServiceRequestState {
  final String serviceRequestId;
  const ProposalSent({required this.serviceRequestId});
  @override
  List<Object?> get props => [serviceRequestId];
}

class ProposalSendError extends ServiceRequestState {
  final String message;
  const ProposalSendError({required this.message});
  @override
  List<Object?> get props => [message];
}

class StartWorkInProgress extends ServiceRequestState {}

class StartWorkSuccess extends ServiceRequestState {
  final String requestId;
  const StartWorkSuccess({required this.requestId});
  @override
  List<Object?> get props => [requestId];
}

class StartWorkError extends ServiceRequestState {
  final String message;
  const StartWorkError({required this.message});
  @override
  List<Object?> get props => [message];
}

class CompleteWorkInProgress extends ServiceRequestState {}

class CompleteWorkSuccess extends ServiceRequestState {
  final String requestId;
  const CompleteWorkSuccess({required this.requestId});
  @override
  List<Object?> get props => [requestId];
}

class CompleteWorkError extends ServiceRequestState {
  final String message;
  const CompleteWorkError({required this.message});
  @override
  List<Object?> get props => [message];
}

class ReviewSubmitting extends ServiceRequestState {}

class ReviewSubmitted extends ServiceRequestState {
  final String serviceRequestId;
  const ReviewSubmitted({required this.serviceRequestId});
  @override
  List<Object?> get props => [serviceRequestId];
}

class ReviewSubmitError extends ServiceRequestState {
  final String message;
  const ReviewSubmitError({required this.message});
  @override
  List<Object?> get props => [message];
}

class CancelServiceRequestInProgress extends ServiceRequestState {}

class CancelServiceRequestSuccess extends ServiceRequestState {
  final String requestId;
  const CancelServiceRequestSuccess({required this.requestId});
  @override
  List<Object?> get props => [requestId];
}

class CancelServiceRequestError extends ServiceRequestState {
  final String message;
  const CancelServiceRequestError({required this.message});
  @override
  List<Object?> get props => [message];
}

class ReloadServiceRequestInProgress extends ServiceRequestState {}

class ReloadServiceRequestSuccess extends ServiceRequestState {
  final ServiceRequestModel request;
  const ReloadServiceRequestSuccess({required this.request});
  @override
  List<Object?> get props => [request];
}

class ReloadServiceRequestError extends ServiceRequestState {
  final String message;
  const ReloadServiceRequestError({required this.message});
  @override
  List<Object?> get props => [message];
}
