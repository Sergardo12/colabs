import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/date_utils.dart';
import 'request_card_shared.dart';

class CompletedRequestCard extends StatelessWidget {
  final String collaboratorName;
  final String? collaboratorImage;
  final double averageRating;
  final String category;
  final String description;
  final String completedAt;
  final String amountLabel;
  final bool rated;
  final VoidCallback onOpenDetail;
  final VoidCallback? onRate;

  const CompletedRequestCard({
    super.key,
    required this.collaboratorName,
    required this.collaboratorImage,
    required this.averageRating,
    required this.category,
    required this.description,
    required this.completedAt,
    required this.amountLabel,
    required this.rated,
    required this.onOpenDetail,
    required this.onRate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final dateLabel = AppDate.formatDateOnly(completedAt);

    return RequestCardShell(
      onTap: null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RequestCollaboratorHeader(
            collaboratorName: collaboratorName,
            collaboratorImage: collaboratorImage,
            averageRating: averageRating,
            category: category,
            trailing: RequestStatusChip(
              label: 'Completado',
              icon: Icons.check_circle_outline_rounded,
              iconColor: colors.acceptedChipText,
              background: colors.quotePanelBackground,
              foreground: colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSizes.paddingM),
          Text(
            description,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: AppSizes.fontL,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSizes.paddingS),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: 16,
                color: colors.acceptedChipText,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Completado el $dateLabel \u2022 Total pagado: $amountLabel',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: AppSizes.fontM,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.paddingM),
          if (rated)
            SizedBox(
              width: double.infinity,
              child: RequestPillButton(
                label: 'Abrir Detalle',
                icon: Icons.receipt_long_outlined,
                background: colors.chipBackground,
                foreground: colors.primary,
                onTap: onOpenDetail,
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: RequestPillButton(
                    label: 'Abrir Detalle',
                    icon: Icons.receipt_long_outlined,
                    background: colors.chipBackground,
                    foreground: colors.primary,
                    onTap: onOpenDetail,
                  ),
                ),
                const SizedBox(width: AppSizes.paddingM),
                Expanded(
                  child: RequestPillButton(
                    label: 'Calificar',
                    icon: Icons.star_rounded,
                    background: colors.primary,
                    foreground: colors.white,
                    onTap: onRate,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
