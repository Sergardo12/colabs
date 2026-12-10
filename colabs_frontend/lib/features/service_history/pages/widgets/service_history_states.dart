import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';

/// Contenedor desplazable para los estados vacío y de error.
///
/// Usa un [CustomScrollView] con [AlwaysScrollableScrollPhysics] para que el
/// pull-to-refresh funcione aunque el contenido no llene la pantalla.
class ServiceHistoryStateBody extends StatelessWidget {
  final Widget child;

  const ServiceHistoryStateBody({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(hasScrollBody: false, child: Center(child: child)),
      ],
    );
  }
}

class ServiceHistoryEmpty extends StatelessWidget {
  const ServiceHistoryEmpty({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.paddingXL),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.history,
            color: context.colors.textSecondary,
            size: AppSizes.serviceHistoryStateIconSize,
          ),
          const SizedBox(height: AppSizes.paddingM),
          Text(
            AppStrings.serviceHistoryEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.textSecondary,
              fontSize: AppSizes.fontL,
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceHistoryError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ServiceHistoryError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSizes.paddingXL),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline,
            color: context.colors.error,
            size: AppSizes.serviceHistoryStateIconSize,
          ),
          const SizedBox(height: AppSizes.paddingM),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.error,
              fontSize: AppSizes.fontL,
            ),
          ),
          const SizedBox(height: AppSizes.paddingM),
          ElevatedButton(
            onPressed: onRetry,
            child: const Text(AppStrings.retry),
          ),
        ],
      ),
    );
  }
}
