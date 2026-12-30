import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/date_utils.dart';
import '../../models/post_model.dart';
import '../../../comments/pages/widgets/comments_bottom_sheet.dart';
import '../../../chat/bloc/chat_bloc.dart';
import '../../../chat/bloc/chat_event.dart';
import 'home_post_media.dart';

class HomePostCard extends StatelessWidget {
  final PostModel post;
  final String? currentUserId;
  final VoidCallback? onToggleLike;
  final ValueChanged<int>? onCommentsCountChanged;

  const HomePostCard({
    super.key,
    required this.post,
    this.onToggleLike,
    this.currentUserId,
    this.onCommentsCountChanged,
  });

  bool get _isOwnPost => currentUserId != null && post.author.id == currentUserId;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.paddingXS),
      decoration: BoxDecoration(
        color: context.colors.background,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.paddingM,
              AppSizes.paddingS,
              AppSizes.paddingM,
              AppSizes.paddingM,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: context.colors.primary.withValues(alpha: 0.1),
                  backgroundImage: post.author.imageProfile != null
                      ? NetworkImage(post.author.imageProfile!)
                      : null,
                  child: post.author.imageProfile == null
                      ? Icon(
                          Icons.person,
                          color: Theme.of(context).iconTheme.color,
                          size: 20,
                        )
                      : null,
                ),
                const SizedBox(width: AppSizes.paddingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 4,
                        runSpacing: 2,
                        children: [
                          Text(
                            '${post.author.name} ${post.author.lastName}'.trim(),
                            style: TextStyle(
                              color: context.colors.textPrimary,
                              fontSize: AppSizes.fontM,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (post.isVerified)
                            Icon(
                              Icons.verified,
                              size: 16,
                              color: context.colors.primary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 2,
                        children: [
                          Text(
                            post.occupation.name,
                            style: TextStyle(
                              color: context.colors.primary,
                              fontSize: AppSizes.fontS,
                            ),
                          ),
                          if (post.averageRating != null) ...[
                            Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: context.colors.primary,
                            ),
                            Text(
                              _formatRating(post.averageRating!),
                              style: TextStyle(
                                color: context.colors.textSecondary,
                                fontSize: AppSizes.fontS,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (post.price != null && post.price!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSizes.paddingS),
                    child: Text(
                      'S/ ${_formatPrice(post.price!)}',
                      style: TextStyle(
                        color: context.colors.primary,
                        fontSize: AppSizes.fontL,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (post.media.isNotEmpty)
            HomePostMedia(media: post.media, height: 220),

          Padding(
            padding: const EdgeInsets.all(AppSizes.paddingS),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _ActionButton(
                      icon: post.isLiked ? Icons.favorite : Icons.favorite_outline,
                      label: '${post.likesCount}',
                      color: post.isLiked
                          ? context.colors.error
                          : context.colors.textSecondary,
                      onTap: onToggleLike,
                    ),
                    const SizedBox(width: AppSizes.paddingS),
                    _ActionButton(
                      icon: Icons.chat_bubble_outline,
                      label: '${post.commentsCount}',
                      color: context.colors.textSecondary,
                      onTap: () => showCommentsBottomSheet(
                        context,
                        postId: post.id,
                        onCountChanged: onCommentsCountChanged,
                      ),
                    ),
                    const Spacer(),
                    if (!_isOwnPost)
                      OutlinedButton(
                        onPressed: () {
                          context.read<ChatBloc>().add(
                                StartConversationRequested(
                                  profileColabId: post.profileColabId,
                                  postId: post.id,
                                  post: post,
                                ),
                              );
                        },
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: context.colors.primary),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.paddingXS,
                            vertical: AppSizes.paddingXS,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppSizes.radiusS),
                          ),
                        ),
                        child: Text(
                          'Cotizar',
                          style: TextStyle(
                            color: context.colors.primary,
                            fontSize: AppSizes.fontS,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSizes.paddingXS),
                Text(
                  post.description,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: AppSizes.fontM,
                  ),
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSizes.paddingS),
                Text(
                  _formatDate(post.createdAt),
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: AppSizes.fontS,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(String createdAt) {
    final date = DateTime.tryParse(
      createdAt.endsWith('Z') ? createdAt : '${createdAt}Z',
    );
    if (date == null) return '';
    return AppDate.formatDateOnly(createdAt);
  }

  static String _formatRating(double value) {
    final fixed = value.toStringAsFixed(1);
    return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
  }

  static String _formatPrice(String value) {
    final parsed = double.tryParse(value.replaceAll(',', '.'));
    if (parsed == null) return value;
    if (parsed % 1 == 0) return parsed.toInt().toString();
    return parsed.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: AppSizes.fontS,
            ),
          ),
        ],
      ),
    );
  }
}
