import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../models/public_colab_model.dart';

class ProfileHeader extends StatelessWidget {
  final PublicColabModel profile;

  const ProfileHeader({super.key, required this.profile});

  static const bool showVerifiedBadge = false;
  static const bool showCertifiedBadge = false;
  static const bool showProPlanBadge = false;

  @override
  Widget build(BuildContext context) {
    final fullName = '${profile.name} ${profile.lastName}'.trim();
    final occupations = profile.occupations
        .map((o) => o.name)
        .where((name) => name.isNotEmpty)
        .join(' • ');

    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.paddingS,
              AppSizes.paddingXS,
              AppSizes.paddingS,
              0,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(
                  Icons.arrow_back,
                  color: context.colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingL),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.colors.surface,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 52,
                  backgroundColor: context.colors.primary.withValues(alpha: 0.08),
                  backgroundImage: profile.imageProfile != null
                      ? NetworkImage(profile.imageProfile!)
                      : null,
                  child: profile.imageProfile == null
                      ? Icon(
                          Icons.person,
                          color: Theme.of(context).iconTheme.color,
                          size: 52,
                        )
                      : null,
                ),
              ),
              const SizedBox(height: AppSizes.paddingM),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      fullName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: AppSizes.fontXXL,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (showVerifiedBadge) ...[
                    const SizedBox(width: AppSizes.paddingXS),
                    const Icon(
                      Icons.verified,
                      color: Color(0xFF1D9BF0),
                      size: 22,
                    ),
                  ],
                ],
              ),
              if (occupations.isNotEmpty) ...[
                const SizedBox(height: AppSizes.paddingS),
                Text(
                  occupations,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: AppSizes.fontL,
                    height: 1.3,
                  ),
                ),
              ],
              if (showCertifiedBadge || showProPlanBadge) ...[
                const SizedBox(height: AppSizes.paddingM),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSizes.paddingS,
                  runSpacing: AppSizes.paddingS,
                  children: [
                    if (showCertifiedBadge)
                      const _StatusPill(
                        icon: Icons.verified_user_outlined,
                        label: 'Colaborador Certificado',
                        backgroundColor: Color(0xFFFFF1E8),
                        foregroundColor: Color(0xFFE85D04),
                      ),
                    if (showProPlanBadge)
                      const _StatusPill(
                        icon: Icons.star_rounded,
                        label: 'Plan Pro Activo',
                        backgroundColor: Color(0xFFFFF8DB),
                        foregroundColor: Color(0xFFB8860B),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSizes.paddingL),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    // TODO: implementar acción de compartir perfil
                  },
                  icon: const Icon(Icons.share_outlined, size: 20),
                  label: const Text(
                    'Compartir',
                    style: TextStyle(
                      fontSize: AppSizes.fontL,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colors.primary,
                    foregroundColor: context.colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusXL),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _StatusPill({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: foregroundColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: AppSizes.fontS,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
