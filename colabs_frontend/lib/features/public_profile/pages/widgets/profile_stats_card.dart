import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../models/public_colab_model.dart';

class ProfileStatsCard extends StatelessWidget {
  final PublicProfileStats stats;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const ProfileStatsCard({
    super.key,
    required this.stats,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSizes.paddingL),
      padding: const EdgeInsets.symmetric(vertical: AppSizes.paddingM),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusL),
        border: Border.all(color: context.colors.textSecondary.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatItem(
                value: '${stats.postCount}',
                label: 'Posts',
                selected: selectedIndex == 0,
                onTap: () => onSelected(0),
              ),
            ),
            _DividerLine(color: context.colors.textSecondary.withValues(alpha: 0.18)),
            Expanded(
              child: _StatItem(
                value: stats.averageRating.toStringAsFixed(1),
                label: stats.totalReviews == 0
                    ? 'Sin reseñas'
                    : stats.totalReviews == 1
                        ? '1 reseña'
                        : '${stats.totalReviews} reseñas',
                selected: selectedIndex == 1,
                onTap: () => onSelected(1),
                valuePrefix: Icon(
                  Icons.star_rounded,
                  size: 22,
                  color: selectedIndex == 1
                      ? context.colors.primary
                      : context.colors.chipText,
                ),
                labelMuted: stats.totalReviews == 0,
              ),
            ),
            _DividerLine(color: context.colors.textSecondary.withValues(alpha: 0.18)),
            Expanded(
              child: _StatItem(
                value: '${stats.totalLikes}',
                label: 'Likes',
                selected: selectedIndex == 2,
                onTap: () => onSelected(2),
                valuePrefix: Icon(
                  Icons.favorite,
                  size: 20,
                  color: selectedIndex == 2
                      ? context.colors.primary
                      : context.colors.error,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DividerLine extends StatelessWidget {
  final Color color;

  const _DividerLine({required this.color});

  @override
  Widget build(BuildContext context) {
    return VerticalDivider(width: 1, thickness: 1, color: color);
  }
}

class _StatItem extends StatelessWidget {
  final String value;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? valuePrefix;
  final bool labelMuted;

  const _StatItem({
    required this.value,
    required this.label,
    required this.selected,
    required this.onTap,
    this.valuePrefix,
    this.labelMuted = false,
  });

  @override
  Widget build(BuildContext context) {
    final valueColor =
        selected ? context.colors.primary : context.colors.textPrimary;
    final labelColor = selected
        ? context.colors.primary
        : (labelMuted ? context.colors.textSecondary : context.colors.textSecondary);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSizes.radiusM),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.paddingXS,
          vertical: AppSizes.paddingS,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (valuePrefix != null) ...[
                  valuePrefix!,
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    value,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: AppSizes.fontXXL,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: labelColor,
                fontSize: AppSizes.fontM,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: selected ? 24 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: context.colors.primary,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
