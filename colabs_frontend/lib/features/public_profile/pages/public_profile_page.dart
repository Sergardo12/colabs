import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../home/models/post_model.dart';
import '../../home/pages/widgets/home_post_card.dart';
import '../../profile/bloc/profile_bloc.dart';
import '../../profile/bloc/profile_state.dart';
import '../bloc/public_profile_bloc.dart';
import '../bloc/public_profile_event.dart';
import '../bloc/public_profile_state.dart';
import 'widgets/empty_state.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_stats_card.dart';
import 'widgets/review_card.dart';

class PublicProfilePage extends StatefulWidget {
  final String userId;

  const PublicProfilePage({super.key, required this.userId});

  @override
  State<PublicProfilePage> createState() => _PublicProfilePageState();
}

class _PublicProfilePageState extends State<PublicProfilePage> {
  int _selectedTab = 0;

  @override
  void initState() {
    super.initState();
    context
        .read<PublicProfileBloc>()
        .add(PublicProfileLoadRequested(userId: widget.userId));
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileBloc>().state;
    final currentUserId =
        profileState is ProfileSuccess ? profileState.user.id : null;
    final isOwnProfile =
        currentUserId != null && currentUserId == widget.userId;

    return Scaffold(
      backgroundColor: context.colors.background,
      body: BlocBuilder<PublicProfileBloc, PublicProfileState>(
        builder: (context, state) {
          if (state is PublicProfileLoading) {
            return Center(
              child: CircularProgressIndicator(color: context.colors.primary),
            );
          }

          if (state is PublicProfileError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.paddingL),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: context.colors.error,
                      size: 48,
                    ),
                    const SizedBox(height: AppSizes.paddingM),
                    Text(
                      state.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.colors.textSecondary),
                    ),
                    const SizedBox(height: AppSizes.paddingM),
                    ElevatedButton(
                      onPressed: () => context.read<PublicProfileBloc>().add(
                            PublicProfileLoadRequested(userId: widget.userId),
                          ),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (state is PublicProfileSuccess) {
            return RefreshIndicator(
              color: context.colors.primary,
              onRefresh: () async {
                context
                    .read<PublicProfileBloc>()
                    .add(PublicProfileLoadRequested(userId: widget.userId));
              },
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: ProfileHeader(profile: state.profile),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSizes.paddingL),
                      child: ProfileStatsCard(
                        stats: state.stats,
                        selectedIndex: _selectedTab,
                        onSelected: (index) =>
                            setState(() => _selectedTab = index),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _buildTabContent(
                        state,
                        isOwnProfile,
                        currentUserId,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }

  Widget _buildTabContent(
    PublicProfileSuccess state,
    bool isOwnProfile,
    String? currentUserId,
  ) {
    if (_selectedTab == 0 || _selectedTab == 2) {
      final posts = _selectedTab == 2
          ? (List<PostModel>.from(state.posts)
              ..sort((a, b) => b.likesCount.compareTo(a.likesCount)))
          : state.posts;

      final showPortfolioHeader = _selectedTab == 0;

      return Column(
        key: ValueKey('posts-$_selectedTab'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showPortfolioHeader)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.paddingL,
                AppSizes.paddingL,
                AppSizes.paddingL,
                AppSizes.paddingS,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Portafolio Reciente',
                      style: TextStyle(
                        color: context.colors.textPrimary,
                        fontSize: AppSizes.fontXL,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isOwnProfile)
                    _UploadNewWorkButton(
                      onPressed: () {
                        // TODO: reutilizar la navegación/acción existente de "Crear Post"
                      },
                    ),
                ],
              ),
            ),
          if (posts.isEmpty)
            const SizedBox(
              width: double.infinity,
              child: EmptyState(
                icon: Icons.post_add,
                title: 'No hay publicaciones',
              ),
            )
          else
            ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                top: AppSizes.paddingS,
                bottom: AppSizes.paddingXL,
              ),
              children: posts
                  .map(
                    (post) => HomePostCard(
                      post: post,
                      currentUserId: currentUserId,
                      onCommentsCountChanged: (count) => context
                          .read<PublicProfileBloc>()
                          .add(PublicProfileCommentsCountUpdated(
                            postId: post.id,
                            commentsCount: count,
                          )),
                    ),
                  )
                  .toList(),
            ),
        ],
      );
    }

    return ListView(
      key: const ValueKey('reviews'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(
        top: AppSizes.paddingL,
        bottom: AppSizes.paddingXL,
      ),
      children: state.reviews.isEmpty
          ? const [
              EmptyState(
                icon: Icons.rate_review_outlined,
                title: 'No hay reseñas',
              ),
            ]
          : state.reviews.map((review) => ReviewCard(review: review)).toList(),
    );
  }
}

class _UploadNewWorkButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _UploadNewWorkButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: context.colors.primary,
        foregroundColor: context.colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      child: const Text(
        'Subir nuevo trabajo',
        style: TextStyle(
          fontSize: AppSizes.fontS,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
