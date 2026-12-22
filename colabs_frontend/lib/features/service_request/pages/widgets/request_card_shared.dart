import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/date_utils.dart';

class RequestCardShell extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const RequestCardShell({
    super.key,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppSizes.radiusM),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSizes.radiusM),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.paddingM),
            child: child,
          ),
        ),
      ),
    );
  }
}

class RequestCollaboratorHeader extends StatelessWidget {
  final String collaboratorName;
  final String? collaboratorImage;
  final double averageRating;
  final String category;
  final Widget trailing;

  const RequestCollaboratorHeader({
    super.key,
    required this.collaboratorName,
    required this.collaboratorImage,
    required this.averageRating,
    required this.category,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ratingText = averageRating > 0
        ? averageRating.toStringAsFixed(1)
        : 'Sin calificaciones';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: colors.primary.withValues(alpha: 0.1),
          backgroundImage:
              collaboratorImage != null && collaboratorImage!.isNotEmpty
                  ? NetworkImage(collaboratorImage!)
                  : null,
          child: collaboratorImage == null || collaboratorImage!.isEmpty
              ? Icon(Icons.person, color: colors.primary, size: 23)
              : null,
        ),
        const SizedBox(width: AppSizes.paddingM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      collaboratorName,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: AppSizes.fontM,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.star, color: Colors.amber, size: 16),
                  const SizedBox(width: 2),
                  Text(
                    ratingText,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: AppSizes.fontS,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                category,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: AppSizes.fontS,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSizes.paddingS),
        trailing,
      ],
    );
  }
}

class RequestStatusChip extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final bool showLiveDot;
  final IconData? icon;
  final Color? iconColor;

  const RequestStatusChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    this.showLiveDot = false,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingM,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: iconColor ?? foreground, size: 16),
            const SizedBox(width: 6),
          ],
          if (showLiveDot) ...[
            _LiveDot(color: foreground),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: AppSizes.fontS,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveDot extends StatefulWidget {
  final Color color;

  const _LiveDot({required this.color});

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _opacity = Tween<double>(begin: 0.25, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class RequestDateLabel extends StatelessWidget {
  final String dateIso;

  const RequestDateLabel({super.key, required this.dateIso});

  static String formatDate(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return value;
    return AppDate.formatScheduled(value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(
          Icons.calendar_today_outlined,
          size: 14,
          color: colors.textSecondary,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            formatDate(dateIso),
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: AppSizes.fontM,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class RequestPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;
  final bool expand;

  const RequestPillButton({
    super.key,
    required this.label,
    this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.expand = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, color: foreground, size: 20),
          const SizedBox(width: AppSizes.paddingS),
        ],
        Text(
          label,
          style: TextStyle(
            color: foreground,
            fontSize: AppSizes.fontL,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );

    final button = Material(
      color: background,
      borderRadius: BorderRadius.circular(AppSizes.buttonHeight / 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.buttonHeight / 2),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: expand
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 28),
            child: Center(child: content),
          ),
        ),
      ),
    );

    if (expand) return button;
    return Align(alignment: Alignment.center, child: IntrinsicWidth(child: button));
  }
}