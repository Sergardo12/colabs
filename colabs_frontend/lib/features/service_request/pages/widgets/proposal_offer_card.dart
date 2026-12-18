import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class ProposalOfferCard extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double averageRating;
  final String amountLabel;
  final bool enabled;
  final bool processing;
  final VoidCallback? onTap;
  final VoidCallback? onAccept;
  final VoidCallback? onReject;

  const ProposalOfferCard({
    super.key,
    required this.name,
    required this.imageUrl,
    required this.averageRating,
    required this.amountLabel,
    required this.enabled,
    required this.processing,
    required this.onTap,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ratingText = averageRating > 0
        ? averageRating.toStringAsFixed(1)
        : 'Sin calificaciones';

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(AppSizes.radiusM),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.paddingM,
            vertical: AppSizes.paddingM,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppSizes.radiusM),
            border: Border.all(color: colors.quotePanelBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: colors.primary.withValues(alpha: 0.1),
                backgroundImage:
                    imageUrl != null && imageUrl!.isNotEmpty ? NetworkImage(imageUrl!) : null,
                child: imageUrl == null || imageUrl!.isEmpty
                    ? Icon(Icons.person, color: colors.primary, size: 22)
                    : null,
              ),
              const SizedBox(width: AppSizes.paddingS),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: AppSizes.fontM,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber, size: 16),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            ratingText,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: AppSizes.fontS,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.paddingS),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    amountLabel,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: AppSizes.fontL,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSizes.paddingS),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ActionCircle(
                        icon: Icons.check,
                        background: colors.acceptAction,
                        foreground: colors.acceptActionForeground,
                        enabled: enabled && onAccept != null,
                        loading: processing,
                        onTap: onAccept,
                        semanticLabel: 'Aceptar cotización',
                      ),
                      const SizedBox(width: AppSizes.paddingS),
                      _ActionCircle(
                        icon: Icons.close,
                        background: colors.rejectAction,
                        foreground: colors.rejectActionForeground,
                        enabled: enabled && onReject != null,
                        loading: processing,
                        onTap: onReject,
                        semanticLabel: 'Rechazar cotización',
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionCircle extends StatelessWidget {
  final IconData icon;
  final Color background;
  final Color foreground;
  final bool enabled;
  final bool loading;
  final VoidCallback? onTap;
  final String semanticLabel;

  const _ActionCircle({
    required this.icon,
    required this.background,
    required this.foreground,
    required this.enabled,
    required this.loading,
    required this.onTap,
    required this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final effective = enabled && !loading;
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: effective ? background : background.withValues(alpha: 0.6),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: effective ? onTap : null,
          child: SizedBox(
            width: AppSizes.proposalActionSize,
            height: AppSizes.proposalActionSize,
            child: loading
                ? Padding(
                    padding: const EdgeInsets.all(9),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: foreground,
                    ),
                  )
                : Icon(icon, color: foreground, size: 20),
          ),
        ),
      ),
    );
  }
}
