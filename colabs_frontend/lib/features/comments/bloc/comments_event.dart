import 'package:equatable/equatable.dart';

abstract class CommentsEvent extends Equatable {
  const CommentsEvent();

  @override
  List<Object?> get props => [];
}

class CommentsLoadRequested extends CommentsEvent {
  final String postId;

  const CommentsLoadRequested({required this.postId});

  @override
  List<Object?> get props => [postId];
}

class CommentSendRequested extends CommentsEvent {
  final String postId;
  final String text;
  final String? parentCommentId;

  const CommentSendRequested({
    required this.postId,
    required this.text,
    this.parentCommentId,
  });

  @override
  List<Object?> get props => [postId, text, parentCommentId];
}
