import 'package:equatable/equatable.dart';

abstract class PublicProfileEvent extends Equatable {
  const PublicProfileEvent();

  @override
  List<Object?> get props => [];
}

class PublicProfileLoadRequested extends PublicProfileEvent {
  final String userId;

  const PublicProfileLoadRequested({required this.userId});

  @override
  List<Object?> get props => [userId];
}

class PublicProfileCommentsCountUpdated extends PublicProfileEvent {
  final String postId;
  final int commentsCount;

  const PublicProfileCommentsCountUpdated({
    required this.postId,
    required this.commentsCount,
  });

  @override
  List<Object?> get props => [postId, commentsCount];
}
