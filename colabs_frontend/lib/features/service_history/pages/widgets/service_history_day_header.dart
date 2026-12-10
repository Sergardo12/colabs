import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class ServiceHistoryDayHeader extends StatelessWidget {
  final String label;

  const ServiceHistoryDayHeader({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSizes.paddingM,
        bottom: AppSizes.paddingS,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: context.colors.textPrimary,
          fontSize: AppSizes.fontM,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
