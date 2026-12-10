import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../models/service_history_item.dart';
import '../../models/service_history_labels.dart';

class ServiceHistoryCard extends StatelessWidget {
  final ServiceHistoryItem item;

  const ServiceHistoryCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isCancelled = item.isCancelled;
    final topText = isCancelled
        ? ServiceHistoryLabels.cancellationText(
            viewerRole: item.viewerRole,
            cancelledBy: item.cancelledBy,
          )
        : item.direction;

    return Container(
      padding: const EdgeInsets.all(AppSizes.paddingM),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _OccupationImage(item: item),
          const SizedBox(width: AppSizes.paddingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  topText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCancelled
                        ? colors.error.withValues(alpha: 0.85)
                        : colors.textSecondary,
                    fontSize: AppSizes.fontS,
                  ),
                ),
                const SizedBox(height: AppSizes.paddingXS),
                Text(
                  item.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: AppSizes.fontL,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSizes.paddingS),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    ServiceHistoryLabels.price(
                      isCancelled ? 0 : item.finalPrice,
                    ),
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: AppSizes.fontL,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OccupationImage extends StatelessWidget {
  final ServiceHistoryItem item;

  const _OccupationImage({required this.item});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const size = AppSizes.serviceHistoryImageSize;
    final image = item.occupation.image;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.radiusM),
      child: Container(
        width: size,
        height: size,
        color: colors.background,
        child: image.isEmpty
            ? Icon(
                Icons.build_outlined,
                color: colors.textSecondary,
                size: AppSizes.fontXXL,
              )
            : Image.network(
                image,
                fit: BoxFit.cover,
                width: size,
                height: size,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.build_outlined,
                  color: colors.textSecondary,
                  size: AppSizes.fontXXL,
                ),
              ),
      ),
    );
  }
}
