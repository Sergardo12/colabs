import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import 'request_card_shared.dart';

class InProgressRequestCard extends StatelessWidget {
  final String collaboratorName;
  final String? collaboratorImage;
  final double averageRating;
  final String category;
  final String description;
  final String createdAt;
  final VoidCallback? onTap;
  final VoidCallback? onChat;

  const InProgressRequestCard({
    super.key,
    required this.collaboratorName,
    required this.collaboratorImage,
    required this.averageRating,
    required this.category,
    required this.description,
    required this.createdAt,
    required this.onTap,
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
              label: 'En progreso',
              background: colors.chipBackground,
              foreground: colors.chipText,
              showLiveDot: true,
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
          RequestDateLabel(dateIso: createdAt),
          const SizedBox(height: AppSizes.paddingM),
          RequestPillButton(
            label: 'Abrir Chat',
            icon: Icons.chat_bubble_outline,
            background:
                chatEnabled ? colors.primary : colors.primary.withValues(alpha: 0.45),
            foreground:
                chatEnabled ? colors.white : colors.white.withValues(alpha: 0.85),
            onTap: onChat,
            expand: false,
          ),
        ],
      ),
    );
  }
}