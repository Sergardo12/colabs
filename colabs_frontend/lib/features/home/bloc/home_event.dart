import 'package:equatable/equatable.dart';

abstract class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => [];
}

class FeedLoadRequested extends HomeEvent {
  const FeedLoadRequested();
}

class FeedLoadMoreRequested extends HomeEvent {
  const FeedLoadMoreRequested();
}

/// Re-sincroniza el feed con el servidor sin mostrar spinner
class FeedRefreshRequested extends HomeEvent {
  const FeedRefreshRequested();
}

/// Alterna el like de un post en el feed
class PostLikeToggled extends HomeEvent {
  final String postId;

  const PostLikeToggled(this.postId);

  @override
  List<Object?> get props => [postId];
}

class HomePostCommentsCountUpdated extends HomeEvent {
  final String postId;
  final int commentsCount;

  const HomePostCommentsCountUpdated({
    required this.postId,
    required this.commentsCount,
  });

  @override
  List<Object?> get props => [postId, commentsCount];
}

class HomeRatingsRequested extends HomeEvent {
  final List<String> profileColabIds;
  final bool invalidateCache;

  const HomeRatingsRequested({
    required this.profileColabIds,
    this.invalidateCache = false,
  });

  @override
  List<Object?> get props => [profileColabIds, invalidateCache];
}

class HomeRatingLoaded extends HomeEvent {
  final String profileColabId;
  final double? averageRating;

  const HomeRatingLoaded({
    required this.profileColabId,
    required this.averageRating,
  });

  @override
  List<Object?> get props => [profileColabId, averageRating];
}
