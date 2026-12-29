import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class HomeHeader extends StatelessWidget {
  final String? avatarUrl;
  final int unreadCount;
  final VoidCallback onAvatarTap;
  final VoidCallback onNotificationsTap;
  final VoidCallback onChatTap;

  const HomeHeader({
    super.key,
    required this.avatarUrl,
    required this.unreadCount,
    required this.onAvatarTap,
    required this.onNotificationsTap,
    required this.onChatTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.paddingL,
        vertical: AppSizes.paddingXS,
      ),
      color: Colors.transparent,
      child: Row(
        children: [
          GestureDetector(
            onTap: onAvatarTap,
            child: CircleAvatar(
              radius: 25,
              backgroundColor: context.colors.primary.withValues(alpha: 0.1),
              backgroundImage:
                  avatarUrl != null ? NetworkImage(avatarUrl!) : null,
              child: avatarUrl == null
                  ? Icon(
                      Icons.person,
                      color: Theme.of(context).iconTheme.color,
                      size: 20,
                    )
                  : null,
            ),
          ),
          Badge.count(
            count: unreadCount,
            isLabelVisible: unreadCount > 0,
            backgroundColor: context.colors.error,
            textColor: context.colors.white,
            offset: const Offset(-4, 2),
            child: IconButton(
              onPressed: onNotificationsTap,
              icon: Icon(
                Icons.notifications_outlined,
                color: Theme.of(context).iconTheme.color,
                size: 23,
              ),
              tooltip: 'Notificaciones',
            ),
          ),
          IconButton(
            onPressed: onChatTap,
            icon: Icon(
              Icons.chat_bubble_outline,
              color: Theme.of(context).iconTheme.color,
              size: 23,
            ),
            tooltip: 'Mensajes',
          ),
          const Spacer(),
          Image.asset(
            'assets/icons/app_icon_gradiant.png',
            width: 40,
            height: 40,
            errorBuilder: (_, __, ___) => Icon(
              Icons.handshake_outlined,
              color: context.colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
