import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/utils/date_utils.dart';
import '../../../core/routes/app_router.dart';
import '../../chat/bloc/chat_bloc.dart';
import '../../chat/bloc/chat_event.dart';
import '../../chat/bloc/chat_state.dart';
import '../../chat/models/conversation_model.dart';
import '../bloc/service_request_bloc.dart';
import '../bloc/service_request_event.dart';
import '../bloc/service_request_state.dart';
import '../models/proposal_model.dart';
import '../models/request_status_filter.dart';
import '../models/service_request_model.dart';
import 'widgets/accepted_request_card.dart';
import 'widgets/cancel_service_dialog.dart';
import 'widgets/completed_request_card.dart';
import 'widgets/in_progress_request_card.dart';
import 'widgets/rating_bottom_sheet.dart';
import 'widgets/reload_service_dialog.dart';
import 'widgets/request_quotes_card.dart';
import 'widgets/request_status_filter_bar.dart';

class MyRequestsPage extends StatefulWidget {
  final double bottomContentPadding;

  const MyRequestsPage({
    super.key,
    this.bottomContentPadding = AppSizes.paddingL,
  });

  @override
  State<MyRequestsPage> createState() => _MyRequestsPageState();
}

class _MyRequestsPageState extends State<MyRequestsPage> {
  RequestStatusFilter _selectedFilter = RequestStatusFilter.pending;
  bool _reloadInProgress = false;

  @override
  void initState() {
    super.initState();
    context.read<ServiceRequestBloc>().add(const MyRequestsLoadRequested());
    context.read<ChatBloc>().add(const ConversationsLoadRequested());
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<ServiceRequestBloc, ServiceRequestState>(
          listenWhen: (previous, current) =>
              current is CancelServiceRequestSuccess ||
              current is CancelServiceRequestError ||
              current is ReloadServiceRequestSuccess ||
              current is ReloadServiceRequestError,
          listener: (context, state) {
            final messenger = ScaffoldMessenger.of(context);
            if (state is CancelServiceRequestSuccess) {
              setState(() => _selectedFilter = RequestStatusFilter.cancelled);
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Servicio cancelado')),
                );
            } else if (state is CancelServiceRequestError) {
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.message)));
            } else if (state is ReloadServiceRequestSuccess) {
              setState(() {
                _selectedFilter = RequestStatusFilter.pending;
                _reloadInProgress = false;
              });
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(content: Text('Servicio vuelto a abrir')),
                );
            } else if (state is ReloadServiceRequestError) {
              setState(() => _reloadInProgress = false);
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(state.message)));
            }
          },
        ),
        BlocListener<ServiceRequestBloc, ServiceRequestState>(
          listenWhen: (previous, current) {
            if (current is! ServiceRequestSuccess) return false;
            if (previous is! ServiceRequestSuccess) {
              return current.actionError != null;
            }
            return current.actionErrorNonce != previous.actionErrorNonce &&
                current.actionError != null;
          },
          listener: (context, state) {
            if (state is! ServiceRequestSuccess || state.actionError == null) {
              return;
            }
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(state.actionError!),
                  backgroundColor: context.colors.error,
                ),
              );
          },
        ),
        BlocListener<ServiceRequestBloc, ServiceRequestState>(
          listenWhen: (previous, current) {
            if (current is! ServiceRequestSuccess) return false;
            if (previous is! ServiceRequestSuccess) {
              return current.acceptedRequestId != null;
            }
            return current.acceptedNonce != previous.acceptedNonce &&
                current.acceptedRequestId != null;
          },
          listener: (context, state) {
            context.read<ChatBloc>().add(const ConversationsLoadRequested());
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: context.colors.surface,
          elevation: 0,
          title: Text(
            'Mis solicitudes',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: AppSizes.fontXL,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Column(
          children: [
            RequestStatusFilterBar(
              selected: _selectedFilter,
              onSelected: (filter) => setState(() => _selectedFilter = filter),
            ),
            Expanded(
              child: BlocListener<ChatBloc, ChatState>(
                listenWhen: (previous, current) =>
                    current is ChatInitial && previous is! ChatInitial,
                listener: (context, state) {
                  if (context.mounted) {
                    context.read<ChatBloc>().add(
                      const ConversationsLoadRequested(),
                    );
                  }
                },
                child: BlocBuilder<ServiceRequestBloc, ServiceRequestState>(
                  buildWhen: (previous, current) =>
                      current is ServiceRequestLoading ||
                      current is ServiceRequestSuccess ||
                      current is ServiceRequestError,
                  builder: (context, state) {
                    if (state is ServiceRequestLoading) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: context.colors.primary,
                        ),
                      );
                    }

                    if (state is ServiceRequestError) {
                      return Center(
                        child: Text(
                          state.message,
                          style: TextStyle(color: context.colors.error),
                        ),
                      );
                    }

                    if (state is ServiceRequestSuccess) {
                      if (state.requests.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.assignment_outlined,
                                color: context.colors.textSecondary,
                                size: 48,
                              ),
                              const SizedBox(height: AppSizes.paddingM),
                              Text(
                                'No tienes solicitudes aÃƒÂºn',
                                style: TextStyle(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      final filteredRequests = state.requests
                          .where((r) => _selectedFilter.matches(r.status))
                          .toList();

                      if (filteredRequests.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.filter_alt_off_outlined,
                                color: context.colors.textSecondary,
                                size: 48,
                              ),
                              const SizedBox(height: AppSizes.paddingM),
                              Text(
                                'No tienes solicitudes en estado '
                                '${_selectedFilter.label}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return BlocBuilder<ChatBloc, ChatState>(
                        builder: (context, chatState) {
                          final conversations = chatState is ConversationsLoaded
                              ? chatState.conversations
                              : <ConversationModel>[];

                          return RefreshIndicator(
                            color: context.colors.primary,
                            onRefresh: () async {
                              context.read<ServiceRequestBloc>().add(
                                const MyRequestsLoadRequested(),
                              );
                            },
                            child: ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(
                                AppSizes.paddingL,
                                AppSizes.paddingL,
                                AppSizes.paddingL,
                                widget.bottomContentPadding,
                              ),
                              itemCount: filteredRequests.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: AppSizes.paddingM),
                              itemBuilder: (context, index) {
                                final request = filteredRequests[index];
                                if (request.status == 'pending') {
                                  final proposals =
                                      state.proposalsByRequest[request.id] ??
                                          const <ProposalModel>[];
                                  return RequestQuotesCard(
                                    description: request.description,
                                    createdAt: request.createdAt,
                                    direction: request.direction,
                                    quotesCount: request.proposalsCount ?? proposals.length,
                                    proposals: proposals,
                                    isLoading: state.loadingProposalRequestIds
                                        .contains(request.id),
                                    error: state.proposalErrorsByRequest[request.id],
                                    processingProposalId: state.processingProposalId,
                                    onHeaderTap: () => Navigator.pushNamed(
                                      context,
                                      AppRouter.myRequestDetail,
                                      arguments: request,
                                    ),
                                    onCancelTap: () => _onCancelTap(request.id),
                                    onRetry: () => context
                                        .read<ServiceRequestBloc>()
                                        .add(
                                          ProposalsLoadRequested(requestId: request.id),
                                        ),
                                    onProfileTap: (proposal) => _openProfile(
                                      context,
                                      proposal.colab.userId,
                                    ),
                                    onAccept: (proposal) =>
                                        _onAcceptProposal(context, proposal),
                                    onReject: (proposal) =>
                                        _onRejectProposal(context, proposal),
                                  );
                                }

                                if (request.status == 'accepted' &&
                                    request.acceptedProposal != null) {
                                  final acceptedProposal =
                                      request.acceptedProposal!;
                                  final conversation = _findConversation(
                                    conversations,
                                    request.id,
                                  );
                                  return AcceptedRequestCard(
                                    collaboratorName:
                                        acceptedProposal.colab.fullName,
                                    collaboratorImage:
                                        acceptedProposal.colab.imageProfile,
                                    averageRating:
                                        acceptedProposal.colab.averageRating,
                                    category: request.occupation.name,
                                    description: request.description,
                                    amountLabel: _formatSolesAmount(
                                      acceptedProposal.amount,
                                    ),
                                    createdAt: request.scheduledAt ?? request.createdAt,
                                    onTap: () => Navigator.pushNamed(
                                      context,
                                      AppRouter.myRequestDetail,
                                      arguments: request,
                                    ),
                                    onCancel: () => _onCancelTap(request.id),
                                    onChat: conversation == null
                                        ? null
                                        : () => Navigator.pushNamed(
                                              context,
                                              AppRouter.chat,
                                              arguments: {
                                                'conversation': conversation,
                                                'post': null,
                                              },
                                            ),
                                  );
                                }

                                if (request.status == 'in_progress' &&
                                    request.acceptedProposal != null) {
                                  final acceptedProposal =
                                      request.acceptedProposal!;
                                  final conversation = _findConversation(
                                    conversations,
                                    request.id,
                                  );
                                  return InProgressRequestCard(
                                    collaboratorName:
                                        acceptedProposal.colab.fullName,
                                    collaboratorImage:
                                        acceptedProposal.colab.imageProfile,
                                    averageRating:
                                        acceptedProposal.colab.averageRating,
                                    category: request.occupation.name,
                                    description: request.description,
                                    createdAt: request.scheduledAt ?? request.createdAt,
                                    onTap: () => Navigator.pushNamed(
                                      context,
                                      AppRouter.myRequestDetail,
                                      arguments: request,
                                    ),
                                    onChat: conversation == null
                                        ? null
                                        : () => Navigator.pushNamed(
                                              context,
                                              AppRouter.chat,
                                              arguments: {
                                                'conversation': conversation,
                                                'post': null,
                                              },
                                            ),
                                  );
                                }

                                if (request.status == 'completed' &&
                                    request.acceptedProposal != null) {
                                  final acceptedProposal =
                                      request.acceptedProposal!;
                                  final rated =
                                      state.ratedIds.contains(request.id);
                                  return CompletedRequestCard(
                                    collaboratorName:
                                        acceptedProposal.colab.fullName,
                                    collaboratorImage:
                                        acceptedProposal.colab.imageProfile,
                                    averageRating:
                                        acceptedProposal.colab.averageRating,
                                    category: request.occupation.name,
                                    description: request.description,
                                    completedAt: request.completionDate ??
                                        request.scheduledAt ??
                                        request.createdAt,
                                    amountLabel: _formatSolesAmountFixed(
                                      acceptedProposal.amount,
                                    ),
                                    rated: rated,
                                    onOpenDetail: () => Navigator.pushNamed(
                                      context,
                                      AppRouter.myRequestDetail,
                                      arguments: request,
                                    ),
                                    onRate: rated
                                        ? null
                                        : () => showRatingBottomSheet(
                                              context,
                                              request,
                                            ),
                                  );
                                }

                                return _ServiceRequestCard(
                                  request: request,
                                  conversation: _findConversation(
                                    conversations,
                                    request.id,
                                  ),
                                  rated: state.ratedIds.contains(request.id),
                                  onChatTap: (conv) => Navigator.pushNamed(
                                    context,
                                    AppRouter.chat,
                                    arguments: {
                                      'conversation': conv,
                                      'post': null,
                                    },
                                  ),
                                  onCancelTap: request.status == 'accepted'
                                      ? () => _onCancelTap(request.id)
                                      : null,
                                  onReloadTap: request.status == 'cancelled' &&
                                          !request.hasBeenReopened &&
                                          !_reloadInProgress
                                      ? () => _onReloadTap(request.id)
                                      : null,
                                );
                              },
                            ),
                          );
                        },
                      );
                    }

                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onCancelTap(String requestId) async {
    final confirmed = await showCancelServiceDialog(context);
    if (confirmed && mounted) {
      context.read<ServiceRequestBloc>().add(
        CancelServiceRequestRequested(serviceRequestId: requestId),
      );
    }
  }

  Future<void> _onReloadTap(String requestId) async {
    final confirmed = await showReloadServiceDialog(context);
    if (confirmed && mounted) {
      setState(() => _reloadInProgress = true);
      context.read<ServiceRequestBloc>().add(
        ReloadServiceRequestRequested(serviceRequestId: requestId),
      );
    }
  }

  String _formatSolesAmount(String rawAmount) {
    final value = double.tryParse(rawAmount.replaceAll(',', '.').trim());
    if (value == null) return 'S/ $rawAmount';
    final isInt = value % 1 == 0;
    final formatted = isInt ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
    return 'S/ $formatted';
  }

  String _formatSolesAmountFixed(String rawAmount) {
    final value = double.tryParse(rawAmount.replaceAll(',', '.').trim());
    if (value == null) return 'S/ $rawAmount';
    return 'S/ ${value.toStringAsFixed(2)}';
  }

  void _onAcceptProposal(BuildContext context, ProposalModel proposal) {
    context.read<ServiceRequestBloc>().add(
      ProposalAcceptRequested(
        proposalId: proposal.id,
        requestId: proposal.serviceRequestId,
      ),
    );
  }

  void _onRejectProposal(BuildContext context, ProposalModel proposal) {
    context.read<ServiceRequestBloc>().add(
      ProposalRejectRequested(
        proposalId: proposal.id,
        requestId: proposal.serviceRequestId,
      ),
    );
  }

  void _openProfile(BuildContext context, String? userId) {
    if (userId == null || userId.isEmpty) return;
    Navigator.pushNamed(context, AppRouter.publicProfile, arguments: userId);
  }

  ConversationModel? _findConversation(
    List<ConversationModel> conversations,
    String serviceRequestId,
  ) {
    try {
      return conversations.firstWhere(
        (c) => c.serviceRequestId == serviceRequestId,
      );
    } catch (_) {
      return null;
    }
  }
}
class _ServiceRequestCard extends StatelessWidget {
  final ServiceRequestModel request;
  final ConversationModel? conversation;
  final void Function(ConversationModel) onChatTap;
  final VoidCallback? onCancelTap;
  final VoidCallback? onReloadTap;
  final bool rated;

  const _ServiceRequestCard({
    required this.request,
    required this.conversation,
    required this.onChatTap,
    this.onCancelTap,
    this.onReloadTap,
    this.rated = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.pushNamed(
        context,
        AppRouter.myRequestDetail,
        arguments: request,
      ),
      borderRadius: BorderRadius.circular(AppSizes.radiusM),
      child: Container(
        padding: const EdgeInsets.all(AppSizes.paddingL),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(AppSizes.radiusM),
          boxShadow: [
            BoxShadow(
              color: context.colors.textSecondary.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.build_outlined,
                  color: context.colors.primary,
                  size: 20,
                ),
                const SizedBox(width: AppSizes.paddingS),
                Expanded(
                  child: Text(
                    request.occupation.name,
                    style: TextStyle(
                      color: context.colors.textPrimary,
                      fontSize: AppSizes.fontL,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (request.status == 'pending' &&
                    request.proposalsCount != null &&
                    request.proposalsCount! > 0)
                  _ProposalsBadge(count: request.proposalsCount!),
                const SizedBox(width: AppSizes.paddingXS),
                _StatusBadge(status: request.status),
                if (request.acceptedProposal != null) ...[
                  const SizedBox(width: AppSizes.paddingXS),
                  _PriceBadge(amount: request.acceptedProposal!.amount),
                ],
              ],
            ),
            const SizedBox(height: AppSizes.paddingS),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: context.colors.textSecondary,
                  size: 16,
                ),
                const SizedBox(width: AppSizes.paddingXS),
                Expanded(
                  child: Text(
                    request.direction,
                    style: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: AppSizes.fontM,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.paddingXS),
            Text(
              request.description,
              style: TextStyle(
                color: context.colors.textPrimary,
                fontSize: AppSizes.fontM,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: AppSizes.paddingM),
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  color: context.colors.textSecondary,
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatDate(request.scheduledAt ?? request.createdAt),
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: AppSizes.fontS,
                  ),
                ),
                const Spacer(),
                if (request.status == 'cancelled') ...[
                  if (onReloadTap != null)
                    GestureDetector(
                      onTap: onReloadTap,
                      child: Container(
                        padding: const EdgeInsets.all(AppSizes.paddingS),
                        decoration: BoxDecoration(
                          color: context.colors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppSizes.radiusS),
                        ),
                        child: Icon(
                          Icons.refresh,
                          color: context.colors.primary,
                          size: 18,
                        ),
                      ),
                    ),
                ] else if (request.status == 'completed') ...[
                  if (!rated)
                    GestureDetector(
                      onTap: () => showRatingBottomSheet(context, request),
                      child: Container(
                        padding: const EdgeInsets.all(AppSizes.paddingS),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppSizes.radiusS),
                        ),
                        child: const Icon(
                          Icons.star_outline,
                          color: Colors.amber,
                          size: 18,
                        ),
                      ),
                    ),
                ] else ...[
                  if (conversation != null &&
                      request.acceptedProposal != null) ...[
                    GestureDetector(
                      onTap: () => onChatTap(conversation!),
                      child: Container(
                        padding: const EdgeInsets.all(AppSizes.paddingS),
                        decoration: BoxDecoration(
                          color: context.colors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppSizes.radiusS),
                        ),
                        child: Icon(
                          Icons.chat_bubble_outline,
                          color: context.colors.primary,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                  if ((request.status == 'pending' ||
                          request.status == 'accepted') &&
                      onCancelTap != null) ...[
                    const SizedBox(width: AppSizes.paddingS),
                    GestureDetector(
                      onTap: onCancelTap,
                      child: Container(
                        padding: const EdgeInsets.all(AppSizes.paddingS),
                        decoration: BoxDecoration(
                          color: context.colors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppSizes.radiusS),
                        ),
                        child: Icon(
                          Icons.cancel_outlined,
                          color: context.colors.error,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return AppDate.formatScheduled(value);
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingS,
        vertical: AppSizes.paddingXS,
      ),
      decoration: BoxDecoration(
        color: _statusColor(context).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
      ),
      child: Text(
        _statusLabel(),
        style: TextStyle(
          color: _statusColor(context),
          fontSize: AppSizes.fontS,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _statusLabel() {
    switch (status) {
      case 'pending':
        return 'Pendiente';
      case 'accepted':
        return 'Aceptado';
      case 'in_progress':
        return 'En progreso';
      case 'completed':
        return 'Completado';
      case 'cancelled':
        return 'Cancelado';
      default:
        return status;
    }
  }

  Color _statusColor(BuildContext context) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.green;
      case 'in_progress':
        return Colors.deepOrange;
      case 'completed':
        return Colors.green;
      case 'cancelled':
        return context.colors.error;
      default:
        return context.colors.textSecondary;
    }
  }
}

class _ProposalsBadge extends StatelessWidget {
  final int count;

  const _ProposalsBadge({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingS,
        vertical: AppSizes.paddingXS,
      ),
      decoration: BoxDecoration(
        color: context.colors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.request_quote_outlined,
            size: 14,
            color: context.colors.primary,
          ),
          const SizedBox(width: 4),
          Text(
            count == 1 ? '1 cotizaciÃƒÂ³n' : '$count cotizaciones',
            style: TextStyle(
              color: context.colors.primary,
              fontSize: AppSizes.fontS,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceBadge extends StatelessWidget {
  final String amount;

  const _PriceBadge({required this.amount});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingS,
        vertical: AppSizes.paddingXS,
      ),
      decoration: BoxDecoration(
        color: context.colors.primary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.payments_outlined,
            size: 14,
            color: context.colors.primary,
          ),
          const SizedBox(width: 4),
          Text(
            'S/ ${_parseCurrency(amount)}',
            style: TextStyle(
              color: context.colors.primary,
              fontSize: AppSizes.fontS,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  String _parseCurrency(String amount) {
    final value = double.tryParse(amount);
    if (value == null) return amount;
    return value.toStringAsFixed(2);
  }
}
