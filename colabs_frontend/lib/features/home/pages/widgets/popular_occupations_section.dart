import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/routes/app_router.dart';
import '../../bloc/popular_occupations_bloc.dart';
import '../../bloc/popular_occupations_event.dart';
import '../../bloc/popular_occupations_state.dart';
import '../../../profile/models/occupation_model.dart';

class PopularOccupationsSection extends StatelessWidget {
  const PopularOccupationsSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingL,
            AppSizes.paddingM,
            AppSizes.paddingL,
            AppSizes.paddingS,
          ),
          child: Text(
            'Especialidades Populares',
            style: TextStyle(
              color: context.colors.textPrimary,
              fontSize: AppSizes.fontL,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        BlocBuilder<PopularOccupationsBloc, PopularOccupationsState>(
          builder: (context, state) {
            if (state is PopularOccupationsInitial ||
                state is PopularOccupationsLoading) {
              return const SizedBox(
                height: 112,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            if (state is PopularOccupationsError) {
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.paddingL,
                  vertical: AppSizes.paddingS,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        state.message,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: AppSizes.fontS,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context
                          .read<PopularOccupationsBloc>()
                          .add(const PopularOccupationsRequested()),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              );
            }

            if (state is PopularOccupationsSuccess) {
              if (state.occupations.isEmpty) {
                return const SizedBox.shrink();
              }
              return SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.paddingL,
                    vertical: AppSizes.paddingXS,
                  ),
                  itemCount: state.occupations.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSizes.paddingM),
                  itemBuilder: (context, index) {
                    final occupation = state.occupations[index];
                    return _OccupationButton(occupation: occupation);
                  },
                ),
              );
            }

            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }
}

class _OccupationButton extends StatelessWidget {
  final OccupationItem occupation;

  const _OccupationButton({required this.occupation});

  @override
  Widget build(BuildContext context) {
    final icon = _iconForOccupation(occupation.name);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final circleColor =
        isDark ? context.colors.surface : const Color(0xFFF0F5FA);

    return Semantics(
      button: true,
      label: occupation.name,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        onTap: () => Navigator.pushNamed(
          context,
          AppRouter.requestMap,
          arguments: {'occupation': occupation},
        ),
        child: SizedBox(
          width: 84,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.35 : 0.12,
                      ),
                      blurRadius: 10,
                      offset: const Offset(2, 4),
                    ),
                  ],
                ),
                child: occupation.image != null && occupation.image!.isNotEmpty
                    ? ClipOval(
                        child: Image.network(
                          occupation.image!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            icon,
                            color: context.colors.primary,
                            size: 30,
                          ),
                        ),
                      )
                    : Icon(
                        icon,
                        color: context.colors.primary,
                        size: 30,
                      ),
              ),
              const SizedBox(height: AppSizes.paddingXS),
              Text(
                occupation.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: AppSizes.fontS,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _iconForOccupation(String name) {
    final key = name
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .trim();

    const map = <String, IconData>{
      'electricidad': Icons.bolt,
      'carpinteria': Icons.carpenter,
      'gasfiteria': Icons.plumbing,
      'reposteria': Icons.cake,
      'jardineria': Icons.yard,
      'pintura': Icons.format_paint,
      'albanileria': Icons.construction,
      'mecanica': Icons.build,
      'limpieza': Icons.cleaning_services,
      'cerrajeria': Icons.vpn_key,
      'mudanza': Icons.local_shipping,
      'tecnico en computadoras': Icons.computer,
      'tecnico en refrigeracion': Icons.ac_unit,
      'instalacion de camaras': Icons.videocam,
      'instalacion de electrodomesticos': Icons.kitchen,
      'cuidado de personas': Icons.favorite,
      'peluqueria y barberia': Icons.content_cut,
      'clases particulares': Icons.menu_book,
      'fotografia y video': Icons.photo_camera,
    };

    return map[key] ?? Icons.handyman;
  }
}
