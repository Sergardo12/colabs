import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/date_utils.dart';
import '../../models/proposal_model.dart';
import 'proposal_offer_card.dart';

class RequestQuotesCard extends StatelessWidget {
  final String description;
  final String createdAt;
  final String direction;
  final int quotesCount;
  final List<ProposalModel> proposals;
  final bool isLoading;
  final String? error;
  final String? processingProposalId;
  final VoidCallback onHeaderTap;
  final VoidCallback onCancelTap;
  final VoidCallback onRetry;
  final void Function(ProposalModel proposal) onProfileTap;
  final void Function(ProposalModel proposal) onAccept;
  final void Function(ProposalModel proposal) onReject;

  const RequestQuotesCard({
    super.key,
    required this.description,
    required this.createdAt,
    required this.direction,
    required this.quotesCount,
    required this.proposals,
    required this.isLoading,
    required this.error,
    required this.processingProposalId,
    required this.onHeaderTap,
    required this.onCancelTap,
    required this.onRetry,
    required this.onProfileTap,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final count = proposals.isNotEmpty ? proposals.length : quotesCount;
    final quoteLabel = count == 1 ? '1 Cotización' : '$count Cotizaciones';
    final location = direction.trim();
    final meta = location.isEmpty
        ? 'Publicado ${AppDate.timeAgo(createdAt)}'
        : 'Publicado ${AppDate.timeAgo(createdAt)} • $location';
    final showQuotes = proposals.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        boxShadow: [
          BoxShadow(
            color: colors.textSecondary.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.paddingL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingM,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.chipBackground,
                    borderRadius: BorderRadius.circular(AppSizes.radiusXL),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sell_outlined,
                        size: 16,
                        color: colors.chipText,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        quoteLabel,
                        style: TextStyle(
                          color: colors.chipText,
                          fontSize: AppSizes.fontS,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: onCancelTap,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.textSecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.paddingS,
                      vertical: AppSizes.paddingXS,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Cancelar'),
                ),
              ],
            ),
            const SizedBox(height: AppSizes.paddingM),
            InkWell(
              onTap: onHeaderTap,
              borderRadius: BorderRadius.circular(AppSizes.radiusS),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    description,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: AppSizes.fontXL,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingS),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          meta,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: AppSizes.fontM,
                            height: 1.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (showQuotes) ...[
              const SizedBox(height: AppSizes.paddingL),
              Text(
                'Ofertas disponibles para aceptar:',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: AppSizes.fontM,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: AppSizes.paddingS),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSizes.paddingS),
                decoration: BoxDecoration(
                  color: colors.quotePanelBackground,
                  borderRadius: BorderRadius.circular(AppSizes.radiusM),
                  border: Border.all(color: colors.quotePanelBorder),
                ),
                child: _buildContent(context),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final colors = context.colors;
    if (isLoading && proposals.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.paddingL),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.primary,
            ),
          ),
        ),
      );
    }

    if (error != null && proposals.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSizes.paddingM),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: AppSizes.fontM,
              ),
            ),
            const SizedBox(height: AppSizes.paddingS),
            TextButton(
              onPressed: onRetry,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (proposals.isEmpty) {
      return const SizedBox.shrink();
    }

    final list = ListView.separated(
      shrinkWrap: true,
      primary: false,
      padding: EdgeInsets.zero,
      physics: const ClampingScrollPhysics(),
      itemCount: proposals.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSizes.paddingS),
      itemBuilder: (context, index) {
        final proposal = proposals[index];
        final isProcessing = processingProposalId == proposal.id;
        return ProposalOfferCard(
          name: proposal.colab.fullName.isEmpty
              ? 'Colaborador'
              : proposal.colab.fullName,
          imageUrl: proposal.colab.imageProfile,
          averageRating: proposal.colab.averageRating,
          amountLabel: _formatAmount(proposal.amount),
          enabled: processingProposalId == null,
          processing: isProcessing,
          onTap: () => onProfileTap(proposal),
          onAccept: () => onAccept(proposal),
          onReject: () => onReject(proposal),
        );
      },
    );

    if (proposals.length <= 3) {
      return list;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: (AppSizes.proposalCardMaxHeight * 3) +
            (AppSizes.paddingS * 2),
      ),
      child: Scrollbar(
        thumbVisibility: true,
        child: list,
      ),
    );
  }

  String _formatAmount(double amount) {
    final isInteger = amount % 1 == 0;
    final value = isInteger ? amount.toStringAsFixed(0) : amount.toStringAsFixed(2);
    return 'S/ $value';
  }
}
