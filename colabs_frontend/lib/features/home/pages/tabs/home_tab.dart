import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/routes/app_router.dart';
import '../../bloc/home_bloc.dart';
import '../../bloc/home_event.dart';
import '../../bloc/home_state.dart';
import '../../../chat/bloc/chat_bloc.dart';
import '../../../chat/bloc/chat_state.dart';
import '../../../profile/bloc/profile_bloc.dart';
import '../../../profile/bloc/profile_state.dart';
import '../../../notifications/bloc/notification_bloc.dart';
import '../../../notifications/bloc/notification_state.dart';
import '../widgets/home_post_card.dart';
import '../widgets/home_header.dart';
import '../widgets/popular_occupations_section.dart';
import '../widgets/bottom_nav_bar.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<HomeBloc>().add(const FeedLoadRequested());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      context.read<HomeBloc>().add(const FeedLoadMoreRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<ProfileBloc>().state;
    final currentUserId =
        profileState is ProfileSuccess ? profileState.user.id : null;
    final isColab = profileState is ProfileSuccess && profileState.colab != null;
    final avatarUrl =
        profileState is ProfileSuccess ? profileState.user.imageProfile : null;
    final unread = context.select<NotificationBloc, int>((bloc) {
      final state = bloc.state;
      return state is NotificationLoaded ? state.unreadCount : 0;
    });

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          HomeHeader(
            avatarUrl: avatarUrl,
            unreadCount: unread,
            onAvatarTap: () => Scaffold.of(context).openDrawer(),
            onNotificationsTap: () =>
                Navigator.pushNamed(context, AppRouter.notifications),
            onChatTap: () =>
                Navigator.pushNamed(context, AppRouter.conversations),
          ),
          Expanded(
            child: BlocListener<ChatBloc, ChatState>(
              listenWhen: (previous, current) =>
                  current is ConversationCreated &&
                  previous is! ConversationCreated,
              listener: (context, state) {
                if (state is ConversationCreated && context.mounted) {
                  Navigator.pushNamed(
                    context,
                    AppRouter.chat,
                    arguments: {
                      'conversation': state.conversation,
                      'post': state.post,
                    },
                  );
                }
              },
              child: BlocBuilder<HomeBloc, HomeState>(
                builder: (context, state) {
                  if (state is HomeLoading) {
                    return Center(
                      child: CircularProgressIndicator(
                        color: context.colors.primary,
                      ),
                    );
                  }

                  if (state is HomeError) {
                    return Center(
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
                            style: TextStyle(
                              color: context.colors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppSizes.paddingM),
                          ElevatedButton(
                            onPressed: () => context
                                .read<HomeBloc>()
                                .add(const FeedLoadRequested()),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }

                  if (state is HomeSuccess) {
                    return RefreshIndicator(
                      color: context.colors.primary,
                      onRefresh: () async {
                        context
                            .read<HomeBloc>()
                            .add(const FeedRefreshRequested());
                      },
                      child: ListView.builder(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.only(
                          bottom: ColabsBottomNav.contentInsetOf(context),
                        ),
                        itemCount: state.posts.length + 3,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return _PrimaryActionButton(isColab: isColab);
                          }

                          if (index == 1) {
                            return const PopularOccupationsSection();
                          }

                          if (index <= state.posts.length + 1) {
                            final post = state.posts[index - 2];
                            return HomePostCard(
                              key: ValueKey(post.id),
                              post: post,
                              currentUserId: currentUserId,
                              onToggleLike: () => context
                                  .read<HomeBloc>()
                                  .add(PostLikeToggled(post.id)),
                              onCommentsCountChanged: (count) => context
                                  .read<HomeBloc>()
                                  .add(HomePostCommentsCountUpdated(
                                    postId: post.id,
                                    commentsCount: count,
                                  )),
                            );
                          }

                          if (state is HomeLoadingMore) {
                            return Padding(
                              padding: const EdgeInsets.all(AppSizes.paddingL),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: context.colors.primary,
                                ),
                              ),
                            );
                          }

                          return const SizedBox.shrink();
                        },
                      ),
                    );
                  }

                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final bool isColab;

  const _PrimaryActionButton({required this.isColab});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.paddingL,
        AppSizes.paddingXS,
        AppSizes.paddingL,
        AppSizes.paddingXS,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusXL),
        onTap: () {
          if (isColab) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Próximamente')),
            );
          } else {
            Navigator.pushNamed(context, AppRouter.becomeColab);
          }
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.paddingM,
            vertical: AppSizes.paddingS,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                context.colors.primary,
                Color.lerp(
                  context.colors.primary,
                  context.colors.white,
                  0.22,
                )!,
                context.colors.primary,
              ],
            ),
            borderRadius: BorderRadius.circular(AppSizes.radiusXL),
          ),
          alignment: Alignment.center,
          child: Text(
            isColab
                ? '¿Qué publicaremos hoy?'
                : '¿Desea convertirse en Colaborador?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.white,
              fontSize: AppSizes.fontM,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
