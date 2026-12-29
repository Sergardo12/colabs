import 'package:flutter/material.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/constants/app_strings.dart';

class ColabsBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool isColaborador;

  const ColabsBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.isColaborador,
  });

  static const double _barHeight = 50;
  static const double _bottomMargin = AppSizes.paddingXS;
  static const double _horizontalMargin = AppSizes.paddingM;
  static const double _centerSize = 40;
  static const double _pillWidth = 52;
  static const double _pillHeight = 35;

  static double contentInsetOf(BuildContext context) {
    return _barHeight + _bottomMargin + MediaQuery.of(context).padding.bottom;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final brightness = Theme.of(context).brightness;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        media.padding.left + _horizontalMargin,
        0,
        media.padding.right + _horizontalMargin,
        media.padding.bottom + _bottomMargin,
      ),
      child: LiquidGlassLayer(
        settings: LiquidGlassSettings.ios27Regular(brightness: brightness),
        defaultAppearance: LiquidGlassAppearance.ios27Regular(
          brightness: brightness,
        ),
        fake: AppSizes.forceLiquidGlassFake,
        child: LiquidGlass(
          shape: const LiquidRoundedSuperellipse(borderRadius: 999),
          shadows: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
          child: SizedBox(
            height: _barHeight,
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: _NavItem(
                    icon: Icons.home_outlined,
                    iconActive: Icons.home,
                    index: 0,
                    currentIndex: currentIndex,
                    onTap: onTap,
                    label: AppStrings.navHome,
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    icon: Icons.group_outlined,
                    iconActive: Icons.group,
                    index: 1,
                    currentIndex: currentIndex,
                    onTap: onTap,
                    label: AppStrings.navColabs,
                  ),
                ),
                Expanded(
                  child: _CenterAction(
                    onTap: () => onTap(2),
                    label: AppStrings.navRequestService,
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    icon: Icons.checklist_outlined,
                    iconActive: Icons.checklist,
                    index: 3,
                    currentIndex: currentIndex,
                    onTap: onTap,
                    label: AppStrings.navRequests,
                  ),
                ),
                Expanded(
                  child: _NavItem(
                    icon: isColaborador
                        ? Icons.assignment_outlined
                        : Icons.favorite_outline,
                    iconActive: isColaborador
                        ? Icons.assignment
                        : Icons.favorite,
                    index: 4,
                    currentIndex: currentIndex,
                    onTap: onTap,
                    label: isColaborador
                        ? AppStrings.navSpecialtyRequests
                        : AppStrings.navFavorites,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData iconActive;
  final int index;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final String label;

  const _NavItem({
    required this.icon,
    required this.iconActive,
    required this.index,
    required this.currentIndex,
    required this.onTap,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = index == currentIndex;
    final activeColor = Theme.of(context).iconTheme.color;
    final inactiveColor = context.colors.textSecondary;

    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: ColabsBottomNav._pillWidth,
            height: ColabsBottomNav._pillHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive
                  ? context.colors.navBarBubble.withValues(alpha: 0.22)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(
                ColabsBottomNav._pillHeight / 2,
              ),
            ),
            child: Icon(
              isActive ? iconActive : icon,
              color: isActive ? activeColor : inactiveColor,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterAction extends StatelessWidget {
  final VoidCallback onTap;
  final String label;

  const _CenterAction({required this.onTap, required this.label});

  @override
  Widget build(BuildContext context) {
    final color = context.colors.navBarBubble;

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Container(
            width: ColabsBottomNav._centerSize,
            height: ColabsBottomNav._centerSize,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.35),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.search,
              color: context.colors.white,
              size: 26,
            ),
          ),
        ),
      ),
    );
  }
}
