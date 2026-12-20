import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import 'request_card_shared.dart';

class AcceptedRequestCard extends StatelessWidget {
  final String collaboratorName;
  final String? collaboratorImage;
  final double averageRating;
  final String category;
  final String description;
  final String amountLabel;
  final String createdAt;
  final VoidCallback? onTap;
  final VoidCallback? onCancel;
  final VoidCallback? onChat;

  const AcceptedRequestCard({
    super.key,
    required this.collaboratorName,
    required this.collaboratorImage,
    required this.averageRating,
    required this.category,
    required this.description,
    required this.amountLabel,
    required this.createdAt,
    required this.onTap,
    required this.onCancel,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final chatEnabled = onChat != null;

    return RequestCardShell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RequestCollaboratorHeader(
            collaboratorName: collaboratorName,
            collaboratorImage: collaboratorImage,
            averageRating: averageRating,
            category: category,
            trailing: RequestStatusChip(
              label: 'Aceptado',
              background: colors.acceptedChipBackground,
              foreground: colors.acceptedChipText,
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
            children: [
              Text(
                amountLabel,
                style: TextStyle(
                  color: colors.primary,
                  fontSize: AppSizes.fontL,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  '•',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: AppSizes.fontM,
                  ),
                ),
              ),
              Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  RequestDateLabel.formatDate(createdAt),
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: AppSizes.fontM,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.paddingS),
          Row(
            children: [
              Expanded(
                child: RequestPillButton(
                  label: 'Cancelar',
                  background: colors.rejectAction,
                  foreground: colors.rejectActionForeground,
                  onTap: onCancel,
                ),
              ),
              const SizedBox(width: AppSizes.paddingM),
              Expanded(
                child: RequestPillButton(
                  label: 'Abrir Chat',
                  background: chatEnabled
                      ? colors.primary
                      : colors.primary.withValues(alpha: 0.45),
                  foreground: chatEnabled
                      ? colors.white
                      : colors.white.withValues(alpha: 0.85),
                  onTap: onChat,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}