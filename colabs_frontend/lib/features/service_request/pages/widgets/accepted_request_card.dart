import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/date_utils.dart';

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

  String _formatDate(String value) {
    final date = AppDate.fromApi(value);
    return '${date.day}/${date.month}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ratingText = averageRating > 0
        ? averageRating.toStringAsFixed(1)
        : 'Sin calificaciones';
    final chatEnabled = onChat != null;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radiusM),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: colors.primary.withValues(alpha: 0.1),
                      backgroundImage:
                          collaboratorImage != null && collaboratorImage!.isNotEmpty
                              ? NetworkImage(collaboratorImage!)
                              : null,
                      child: collaboratorImage == null || collaboratorImage!.isEmpty
                          ? Icon(Icons.person, color: colors.primary, size: 28)
                          : null,
                    ),
                    const SizedBox(width: AppSizes.paddingM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  collaboratorName,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: AppSizes.fontL,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.star, color: Colors.amber, size: 16),
                              const SizedBox(width: 2),
                              Text(
                                ratingText,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: AppSizes.fontS,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            category,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: AppSizes.fontM,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSizes.paddingS),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSizes.paddingM,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colors.acceptedChipBackground,
                        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
                      ),
                      child: Text(
                        'Aceptado',
                        style: TextStyle(
                          color: colors.acceptedChipText,
                          fontSize: AppSizes.fontS,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.paddingM),
                Text(
                  description,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: AppSizes.fontXL,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSizes.paddingM),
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
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _formatDate(createdAt),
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
                const SizedBox(height: AppSizes.paddingL),
                Row(
                  children: [
                    Expanded(
                      child: _PillButton(
                        label: 'Cancelar',
                        background: colors.rejectAction,
                        foreground: colors.rejectActionForeground,
                        onTap: onCancel,
                      ),
                    ),
                    const SizedBox(width: AppSizes.paddingM),
                    Expanded(
                      child: _PillButton(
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
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  const _PillButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppSizes.buttonHeight / 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.buttonHeight / 2),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: AppSizes.buttonHeight,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: AppSizes.fontL,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}