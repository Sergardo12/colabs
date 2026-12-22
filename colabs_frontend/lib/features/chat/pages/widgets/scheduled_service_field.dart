import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class ScheduledServiceField extends StatelessWidget {
  final DateTime value;
  final String? errorText;
  final VoidCallback onPickDate;
  final VoidCallback onPickTime;

  const ScheduledServiceField({
    super.key,
    required this.value,
    required this.errorText,
    required this.onPickDate,
    required this.onPickTime,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final local = value.toLocal();
    final dateText =
        '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
    final timeText = TimeOfDay.fromDateTime(local).format(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fecha del servicio',
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: AppSizes.fontM,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSizes.paddingS),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onPickDate,
                borderRadius: BorderRadius.circular(AppSizes.radiusM),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingM,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(AppSizes.radiusM),
                    border: Border.all(
                      color: errorText != null ? colors.error : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today_outlined,
                          color: colors.primary, size: 20),
                      const SizedBox(width: AppSizes.paddingS),
                      Expanded(
                        child: Text(
                          dateText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: AppSizes.fontM,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSizes.paddingS),
            Expanded(
              child: InkWell(
                onTap: onPickTime,
                borderRadius: BorderRadius.circular(AppSizes.radiusM),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingM,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: colors.background,
                    borderRadius: BorderRadius.circular(AppSizes.radiusM),
                    border: Border.all(
                      color: errorText != null ? colors.error : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time, color: colors.primary, size: 18),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          timeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: AppSizes.fontM,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: TextStyle(color: colors.error, fontSize: AppSizes.fontS),
          ),
        ],
      ],
    );
  }
}
