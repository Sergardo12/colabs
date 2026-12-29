import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../models/occupation_model.dart';

class EditOccupationsSection extends StatelessWidget {
  final List<OccupationItem> occupations;
  final List<String> selectedIds;
  final ValueChanged<String> onToggle;

  const EditOccupationsSection({
    super.key,
    required this.occupations,
    required this.selectedIds,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ocupaciones',
          style: TextStyle(
            color:      context.colors.textPrimary,
            fontSize:   AppSizes.fontL,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSizes.paddingS),
        Wrap(
          spacing:    AppSizes.paddingS,
          runSpacing: AppSizes.paddingS,
          children: occupations.map((occ) {
            final isSelected = selectedIds.contains(occ.id);
            return GestureDetector(
              onTap: () => onToggle(occ.id),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.paddingM,
                  vertical:   AppSizes.paddingS,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? context.colors.primary : context.colors.surface,
                  borderRadius: BorderRadius.circular(AppSizes.radiusXL),
                  border: Border.all(
                    color: isSelected
                        ? context.colors.primary
                        : context.colors.textSecondary.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected) ...[
                      const Icon(Icons.check, color: Colors.white, size: 16),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      occ.name,
                      style: TextStyle(
                        color: isSelected ? context.colors.white : context.colors.textPrimary,
                        fontSize:   AppSizes.fontM,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
